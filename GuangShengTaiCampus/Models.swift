import Foundation

/// One course entry parsed from the academic-affairs timetable page.
/// `weekday`: 1 = Monday ... 7 = Sunday.
struct Course: Codable, Identifiable, Hashable {
    var name: String
    var teacher: String
    var location: String
    var weekday: Int
    var startPeriod: Int
    var endPeriod: Int
    var weeksText: String
    var weeks: [Int]
    /// "P" = partial reschedule, "O" = overall reschedule, "" = none.
    var adjustMark: String

    var id: String {
        "\(name)|\(weekday)|\(startPeriod)-\(endPeriod)|\(weeksText)|\(teacher)|\(location)"
    }

    var startMinutes: Int {
        PeriodClock.startMinutes(period: startPeriod)
    }

    var endMinutes: Int {
        PeriodClock.endMinutes(period: endPeriod)
    }

    var startTimeText: String { PeriodClock.text(minutes: startMinutes) }
    var endTimeText: String { PeriodClock.text(minutes: endMinutes) }
    var timeRangeText: String { "\(startTimeText)-\(endTimeText)" }
    var periodText: String {
        startPeriod == endPeriod ? "第\(startPeriod)节" : "第\(startPeriod)-\(endPeriod)节"
    }
}

/// Period -> clock mapping, taken from the school's 2026 级作息时间表:
/// 上午 1-4 节 08:30-11:20, 中午 12:20-13:50, 下午 5-8 节 14:10-17:30,
/// 晚上 9-12 节 18:30-21:40.
enum PeriodClock {
    private static let starts: [Int: Int] = [
        1: 8 * 60 + 30, 2: 9 * 60 + 10, 3: 10 * 60, 4: 10 * 60 + 40,
        5: 14 * 60 + 10, 6: 15 * 60, 7: 16 * 60, 8: 16 * 60 + 50,
        9: 18 * 60 + 30, 10: 19 * 60 + 20, 11: 20 * 60 + 10, 12: 21 * 60,
        13: 12 * 60 + 20, 14: 13 * 60 + 10
    ]
    private static let ends: [Int: Int] = [
        1: 9 * 60 + 10, 2: 9 * 60 + 50, 3: 10 * 60 + 40, 4: 11 * 60 + 20,
        5: 14 * 60 + 50, 6: 15 * 60 + 40, 7: 16 * 60 + 40, 8: 17 * 60 + 30,
        9: 19 * 60 + 10, 10: 20 * 60, 11: 20 * 60 + 50, 12: 21 * 60 + 40,
        13: 13 * 60, 14: 13 * 60 + 50
    ]

    static func startMinutes(period: Int) -> Int { starts[period] ?? 8 * 60 }
    static func endMinutes(period: Int) -> Int { ends[period] ?? 9 * 60 + 40 }

    static func text(minutes: Int) -> String {
        String(format: "%02d:%02d", minutes / 60, minutes % 60)
    }
}

/// Student information read from the portal's personal-info page.
struct StudentProfile: Codable, Hashable {
    var name: String
    var studentID: String
    var college: String
    var major: String
    var className: String
    var grade: String
    var gender: String

    var isEmpty: Bool {
        name.isEmpty && studentID.isEmpty && college.isEmpty
            && major.isEmpty && className.isEmpty
    }
}

struct GradeItem: Codable, Identifiable, Hashable {
    var semester: String
    var courseName: String
    var score: String
    var credit: String
    var courseNature: String

    var id: String { "\(semester)|\(courseName)|\(score)" }
}

struct TimetableResult {
    var courses: [Course]
    var semesters: [String]
    var selectedSemester: String
    var remark: String
}

enum JWError: LocalizedError {
    case sessionExpired
    case network(String)
    case parseFailed(String)

    var errorDescription: String? {
        switch self {
        case .sessionExpired:
            return "登录已失效，请重新登录教务系统。"
        case .network(let detail):
            return "连不上学校教务系统（\(detail)）。学校域名对境外网络不通，请切换到国内网络或校园网后重试。"
        case .parseFailed(let detail):
            return "数据解析失败：\(detail)"
        }
    }
}
