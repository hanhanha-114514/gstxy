import Foundation
import UserNotifications

/// Schedule state + local cache + class reminders.
@MainActor
final class ScheduleStore: ObservableObject {
    @Published var courses: [Course] = []
    @Published var semesters: [String] = []
    @Published var semester: String = ""
    @Published var currentWeek: Int = 1
    @Published var totalWeeks: Int = 22
    @Published var remark: String = ""
    @Published var lastUpdated: Date?
    @Published var isLoading: Bool = false
    @Published var errorMessage: String?
    @Published var profile: StudentProfile?

    private let client = JWClient()
    private let cacheFile = "timetable-cache.json"

    private struct Cache: Codable {
        var courses: [Course]
        var semesters: [String]
        var semester: String
        var currentWeek: Int
        var totalWeeks: Int
        var remark: String
        var savedAt: Date
        /// Monday of teaching week 1, calibrated from the portal label.
        var weekOneMonday: Date
        var profile: StudentProfile?
    }

    private var weekOneMonday: Date = ScheduleStore.fallbackWeekOneMonday()

    init() {
        loadCache()
        recalculateCurrentWeek()
    }

    /// Fallback only (2026-2027-1 week 1 Monday, inferred). The portal's
    /// 第N周/M周 label recalibrates this on every successful refresh.
    static func fallbackWeekOneMonday() -> Date {
        var c = DateComponents()
        c.year = 2026; c.month = 8; c.day = 31
        return Calendar(identifier: .gregorian).date(from: c) ?? Date()
    }

    func recalculateCurrentWeek(now: Date = Date()) {
        let cal = Calendar(identifier: .gregorian)
        let monday = Self.monday(of: now, calendar: cal)
        let days = cal.dateComponents([.day], from: weekOneMonday, to: monday).day ?? 0
        let week = days / 7 + 1
        currentWeek = min(max(week, 1), max(totalWeeks, 1))
    }

    static func monday(of date: Date, calendar: Calendar) -> Date {
        let weekday = calendar.component(.weekday, from: date) // 1=Sun...7=Sat
        let offset = (weekday + 5) % 7 // days since Monday
        let start = calendar.startOfDay(for: date)
        return calendar.date(byAdding: .day, value: -offset, to: start) ?? start
    }

    /// 1 = Monday ... 7 = Sunday for a date.
    static func weekdayIndex(of date: Date) -> Int {
        let weekday = Calendar(identifier: .gregorian).component(.weekday, from: date)
        return (weekday + 5) % 7 + 1
    }

    func courses(week: Int, weekday: Int) -> [Course] {
        courses
            .filter { $0.weekday == weekday && ($0.weeks.isEmpty || $0.weeks.contains(week)) }
            .sorted { $0.startMinutes < $1.startMinutes }
    }

    func todayCourses(now: Date = Date()) -> [Course] {
        courses(week: currentWeek, weekday: Self.weekdayIndex(of: now))
    }

    func date(forWeek week: Int, weekday: Int) -> Date {
        let cal = Calendar(identifier: .gregorian)
        let offset = (week - 1) * 7 + (weekday - 1)
        return cal.date(byAdding: .day, value: offset, to: weekOneMonday) ?? weekOneMonday
    }

    // MARK: - Refresh

    func refresh(session: SessionStore) async {
        guard !isLoading else { return }
        isLoading = true
        errorMessage = nil
        defer { isLoading = false }
        do {
            let result = try await client.fetchTimetable(semester: semester)
            courses = result.courses
            semesters = result.semesters
            if !result.selectedSemester.isEmpty { semester = result.selectedSemester }
            remark = result.remark
            if let week = await client.fetchCurrentWeek() {
                totalWeeks = week.total
                // Calibrate week-1 Monday from the portal's current week.
                let cal = Calendar(identifier: .gregorian)
                let thisMonday = Self.monday(of: Date(), calendar: cal)
                if let calibrated = cal.date(
                    byAdding: .day, value: -(week.current - 1) * 7, to: thisMonday
                ) {
                    weekOneMonday = calibrated
                }
            }
            recalculateCurrentWeek()
            if let fetched = await client.fetchProfile() { profile = fetched }
            lastUpdated = Date()
            saveCache()
            await NotificationManager.shared.reschedule(store: self)
        } catch is CancellationError {
            // A superseded refresh (e.g. view re-appeared) is not an error.
            return
        } catch let error as JWError {
            if case .sessionExpired = error {
                session.markSessionExpired()
            }
            errorMessage = error.localizedDescription
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func changeSemester(_ newSemester: String, session: SessionStore) async {
        semester = newSemester
        await refresh(session: session)
    }

    // MARK: - Cache

    private var cacheURL: URL {
        FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
            .appendingPathComponent(cacheFile)
    }

    private func saveCache() {
        let cache = Cache(
            courses: courses, semesters: semesters, semester: semester,
            currentWeek: currentWeek, totalWeeks: totalWeeks, remark: remark,
            savedAt: Date(), weekOneMonday: weekOneMonday, profile: profile
        )
        if let data = try? JSONEncoder().encode(cache) {
            try? data.write(to: cacheURL, options: .atomic)
        }
    }

    private func loadCache() {
        guard let data = try? Data(contentsOf: cacheURL),
              let cache = try? JSONDecoder().decode(Cache.self, from: data) else { return }
        courses = cache.courses
        semesters = cache.semesters
        semester = cache.semester
        totalWeeks = cache.totalWeeks
        remark = cache.remark
        lastUpdated = cache.savedAt
        weekOneMonday = cache.weekOneMonday
        profile = cache.profile
    }
}

/// Local notifications 30 minutes before each class (next 14 days).
@MainActor
final class NotificationManager {
    static let shared = NotificationManager()
    private let prefix = "class-reminder-"
    static let enabledKey = "reminders.enabled"
    static let leadMinutesKey = "reminders.leadMinutes"

    var isEnabled: Bool {
        get { UserDefaults.standard.object(forKey: Self.enabledKey) as? Bool ?? true }
        set { UserDefaults.standard.set(newValue, forKey: Self.enabledKey) }
    }

    var leadMinutes: Int {
        get {
            let v = UserDefaults.standard.integer(forKey: Self.leadMinutesKey)
            return v == 0 ? 30 : v
        }
        set { UserDefaults.standard.set(newValue, forKey: Self.leadMinutesKey) }
    }

    func requestAuthorization() async -> Bool {
        let center = UNUserNotificationCenter.current()
        return (try? await center.requestAuthorization(options: [.alert, .sound, .badge])) ?? false
    }

    func reschedule(store: ScheduleStore) async {
        let center = UNUserNotificationCenter.current()
        let pending = await center.pendingNotificationRequests()
        let old = pending.map { $0.identifier }.filter { $0.hasPrefix(prefix) }
        center.removePendingNotificationRequests(withIdentifiers: old)
        guard isEnabled else { return }
        guard await requestAuthorization() else { return }

        let cal = Calendar(identifier: .gregorian)
        let now = Date()
        var scheduled = 0
        for dayOffset in 0..<14 {
            guard let day = cal.date(byAdding: .day, value: dayOffset, to: now) else { continue }
            let monday = ScheduleStore.monday(of: day, calendar: cal)
            let days = cal.dateComponents(
                [.day], from: store.date(forWeek: 1, weekday: 1), to: monday
            ).day ?? 0
            let week = days / 7 + 1
            guard week >= 1, week <= store.totalWeeks else { continue }
            let weekday = ScheduleStore.weekdayIndex(of: day)
            for course in store.courses(week: week, weekday: weekday) {
                var comps = cal.dateComponents([.year, .month, .day], from: day)
                comps.hour = course.startMinutes / 60
                comps.minute = course.startMinutes % 60
                guard let classStart = cal.date(from: comps) else { continue }
                let fire = classStart.addingTimeInterval(TimeInterval(-leadMinutes * 60))
                guard fire > now, scheduled < 60 else { continue }

                let content = UNMutableNotificationContent()
                content.title = "\(leadMinutes) 分钟后上课"
                content.body = "\(course.name) \(course.timeRangeText)"
                    + (course.location.isEmpty ? "" : " · \(course.location)")
                content.sound = .default
                let trigger = UNCalendarNotificationTrigger(
                    dateMatching: cal.dateComponents(
                        [.year, .month, .day, .hour, .minute], from: fire
                    ),
                    repeats: false
                )
                let id = prefix + course.id + "-\(week)"
                try? await center.add(
                    UNNotificationRequest(identifier: id, content: content, trigger: trigger)
                )
                scheduled += 1
            }
        }
    }
}
