import SwiftUI
import UIKit

struct TodayView: View {
    @EnvironmentObject private var session: SessionStore
    @EnvironmentObject private var store: ScheduleStore

    private var weekdayNames = ["周一", "周二", "周三", "周四", "周五", "周六", "周日"]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                header
            if let error = store.errorMessage {
                    GlassCard {
                        Label(error, systemImage: "wifi.exclamationmark")
                            .font(.system(size: 13))
                            .foregroundColor(.orange)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(14)
                    }
                }
                quickInfo
                todayCard
                if !store.remark.isEmpty {
                    Text(store.remark)
                        .font(.system(size: 12))
                        .foregroundColor(Theme.secondary)
                }
                if let updated = store.lastUpdated {
                    Text("课表更新于 \(updated.formatted(date: .abbreviated, time: .shortened)) · 共 \(store.courses.count) 门课程，下拉刷新")
                        .font(.system(size: 11))
                        .foregroundColor(Theme.secondary)
                }
            }
            .padding(.horizontal, 20)
            .padding(.top, 12)
            .padding(.bottom, 24)
        }
        .background(Theme.background)
        .refreshable { await store.refresh(session: session) }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(Date().formatted(.dateTime.month().day().weekday(.wide)))
                .font(.system(size: 13))
                .foregroundColor(Theme.secondary)
            Text("第 \(store.currentWeek) 周")
                .font(.system(size: 28, weight: .semibold))
                .foregroundColor(Theme.ink)
            if !store.semester.isEmpty {
                Text("\(store.semester) 学期 · 共 \(store.totalWeeks) 周")
                    .font(.system(size: 12))
                    .foregroundColor(Theme.secondary)
            }
        }
    }

    @AppStorage("home.electricityBalance") private var electricityBalance: String = ""
    @AppStorage("home.pickupCodes") private var pickupCodesRaw: String = ""
    @State private var showElectricityEdit = false
    @State private var showPickupEdit = false
    @State private var electricityDraft = ""
    @State private var pickupDraft = ""

    private var nextCourse: Course? {
        let now = Date()
        let cal = Calendar.current
        let minutes = cal.component(.hour, from: now) * 60 + cal.component(.minute, from: now)
        let today = store.todayCourses()
        if let upcoming = today.first(where: { course in
            let parts = course.startTimeText.split(separator: ":").compactMap { Int($0) }
            guard parts.count == 2 else { return false }
            return parts[0] * 60 + parts[1] > minutes
        }) { return upcoming }
        return today.first
    }

    private var quickInfo: some View {
        VStack(spacing: 12) {
            GlassCard {
                VStack(alignment: .leading, spacing: 6) {
                    Label("最近一节课", systemImage: "clock.fill")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundColor(Theme.secondary)
                    if let course = nextCourse {
                        Text(course.name.isEmpty ? "课程" : course.name)
                            .font(.system(size: 20, weight: .semibold))
                            .foregroundColor(Theme.ink)
                        Text("\(course.startTimeText)-\(course.endTimeText) · \(course.location) · \(course.teacher)")
                            .font(.system(size: 13))
                            .foregroundColor(Theme.secondary)
                    } else {
                        Text("今天没有课了")
                            .font(.system(size: 16, weight: .medium))
                            .foregroundColor(Theme.ink)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(16)
            }
            HStack(spacing: 12) {
                GlassCard {
                    VStack(alignment: .leading, spacing: 6) {
                        Label("剩余电量", systemImage: "bolt.fill")
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundColor(Theme.secondary)
                        Text(electricityBalance.isEmpty ? "未填写" : "\(electricityBalance) 度")
                            .font(.system(size: 20, weight: .semibold))
                            .foregroundColor(Theme.ink)
                        Text("完美校园查询后填入")
                            .font(.system(size: 11))
                            .foregroundColor(Theme.secondary)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(14)
                }
                .onTapGesture {
                    electricityDraft = electricityBalance
                    showElectricityEdit = true
                }
                GlassCard {
                    VStack(alignment: .leading, spacing: 6) {
                        Label("取件码", systemImage: "shippingbox.fill")
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundColor(Theme.secondary)
                        Text(pickupCodesRaw.isEmpty ? "暂无" : pickupCodesRaw)
                            .font(.system(size: 16, weight: .semibold))
                            .foregroundColor(Theme.ink)
                            .lineLimit(3)
                        Text("拼多多等快递取件码")
                            .font(.system(size: 11))
                            .foregroundColor(Theme.secondary)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(14)
                }
                .onTapGesture {
                    pickupDraft = pickupCodesRaw
                    showPickupEdit = true
                }
            }
        }
        .alert("剩余电量", isPresented: $showElectricityEdit) {
            TextField("例如 23.5", text: $electricityDraft)
                .keyboardType(.decimalPad)
            Button("保存") { electricityBalance = electricityDraft }
            Button("微信打开完美校园") {
                UIPasteboard.general.string = "完美校园"
                if let url = URL(string: "weixin://") { UIApplication.shared.open(url) }
            }
            Button("支付宝打开完美校园") {
                UIPasteboard.general.string = "完美校园"
                if let url = URL(string: "alipays://platformapi/startapp?saId=10000007&q=%E5%AE%8C%E7%BE%8E%E6%A0%A1%E5%9B%AD") {
                    UIApplication.shared.open(url)
                }
            }
            Button("取消", role: .cancel) {}
        } message: {
            Text("完美校园有微信和支付宝小程序。点下面按钮会复制「完美校园」并打开对应 App，粘贴搜索进入缴费，查到剩余电量（单位：度）后填在这里。")
        }
        .alert("取件码", isPresented: $showPickupEdit) {
            TextField("例如 3-2-5012 菜鸟驿站", text: $pickupDraft)
            Button("保存") { pickupCodesRaw = pickupDraft }
            Button("打开拼多多取件码") {
                if let url = URL(string: "pinduoduo://com.xunmeng.pinduoduo/mdkd/package?tab=ID_CODE&entry_source=11") {
                    UIApplication.shared.open(url)
                }
            }
            Button("清空", role: .destructive) { pickupCodesRaw = "" }
            Button("取消", role: .cancel) {}
        } message: {
            Text("把拼多多等快递的取件码填在这里，取完清空即可。")
        }
    }

    private var todayCard: some View {
        let today = store.todayCourses()
        let weekday = ScheduleStore.weekdayIndex(of: Date())
        return GlassCard {
            VStack(alignment: .leading, spacing: 0) {
                Text("今日课程 · \(weekdayNames[weekday - 1])")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundColor(Theme.ink)
                    .padding(.bottom, 8)
                if today.isEmpty {
                    EmptyStateView(
                        icon: "cup.and.saucer",
                        title: store.courses.isEmpty ? "还没有课表数据" : "今天没课",
                        message: store.courses.isEmpty
                            ? "下拉刷新从教务系统拉取课表。"
                            : "好好休息，或者提前看看明天的课。"
                    )
                } else {
                    ForEach(Array(today.enumerated()), id: \.element.id) { index, course in
                        CourseRow(course: course)
                        if index < today.count - 1 {
                            Divider().background(Theme.hairline)
                        }
                    }
                }
            }
            .padding(16)
        }
    }
}

struct WeekView: View {
    @EnvironmentObject private var session: SessionStore
    @EnvironmentObject private var store: ScheduleStore
    @State private var selectedWeek: Int = 1
    @State private var selectedCourse: Course?
    @AppStorage("schedule.viewMode") private var viewMode: String = "grid"
    private let weekdayNames = ["周一", "周二", "周三", "周四", "周五", "周六", "周日"]

    var body: some View {
        VStack(spacing: 0) {
            header
            weekStrip
            HStack(spacing: 10) {
                VStack(alignment: .leading, spacing: 1) {
                    Text("第 \(selectedWeek) 周")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundColor(Theme.ink)
                    Text("\(weekCourseCount) 门课程")
                        .font(.system(size: 11))
                        .foregroundColor(Theme.secondary)
                }
                Spacer()
                Picker("视图", selection: $viewMode) {
                    Text("列表").tag("list")
                    Text("网格").tag("grid")
                }
                .pickerStyle(.segmented)
                .frame(width: 128)
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 10)

            if let error = store.errorMessage {
                Text(error)
                    .font(.system(size: 12))
                    .foregroundColor(.orange)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 20)
                    .padding(.bottom, 6)
            }

            if viewMode == "grid" {
                ScrollView {
                    VStack(spacing: 14) {
                        if store.courses.isEmpty {
                            GlassCard {
                                EmptyStateView(
                                    icon: "calendar",
                                    title: "还没有课表数据",
                                    message: "下拉刷新从教务系统拉取课表。"
                                )
                            }
                        } else {
                            gridView
                        }
                    }
                    .padding(.horizontal, 12)
                    .padding(.top, 2)
                    .padding(.bottom, 24)
                }
                .refreshable { await store.refresh(session: session) }
            } else {
                ScrollView {
                    VStack(spacing: 14) {
                        ForEach(1...7, id: \.self) { weekday in
                            daySection(weekday: weekday)
                        }
                    }
                    .padding(.horizontal, 20)
                    .padding(.top, 14)
                    .padding(.bottom, 24)
                }
                .refreshable { await store.refresh(session: session) }
            }
        }
        .background(Theme.background)
        .onAppear { selectedWeek = store.currentWeek }
        .onChange(of: store.currentWeek) { _, week in selectedWeek = week }
        .sheet(item: $selectedCourse) { CourseDetailSheet(course: $0) }
    }

    /// Distinct course names in the selected week.
    private var weekCourseCount: Int {
        let names = store.courses
            .filter { $0.weeks.isEmpty || $0.weeks.contains(selectedWeek) }
            .map(\.name)
        return Set(names).count
    }

    private var header: some View {
        HStack(alignment: .firstTextBaseline) {
            Text("课程表")
                .font(.system(size: 28, weight: .semibold))
                .foregroundColor(Theme.ink)
            Spacer()
            if selectedWeek != store.currentWeek {
                Button {
                    withAnimation(.spring(response: 0.3, dampingFraction: 0.85)) {
                        selectedWeek = store.currentWeek
                    }
                } label: {
                    Text("回到本周")
                        .font(.system(size: 12, weight: .medium))
                        .foregroundColor(Theme.accent)
                }
            }
            if !store.semesters.isEmpty {
                Menu {
                    ForEach(store.semesters, id: \.self) { sem in
                        Button(sem) {
                            Task { await store.changeSemester(sem, session: session) }
                        }
                    }
                } label: {
                    HStack(spacing: 4) {
                        Text(store.semester.isEmpty ? "学期" : store.semester)
                        Image(systemName: "chevron.up.chevron.down")
                            .font(.system(size: 10))
                    }
                    .font(.system(size: 12, weight: .medium))
                    .foregroundColor(Theme.accent)
                }
                .padding(.leading, 12)
            }
        }
        .padding(.horizontal, 20)
        .padding(.top, 12)
    }

    private var weekStrip: some View {
        ScrollViewReader { proxy in
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(1...max(store.totalWeeks, 1), id: \.self) { week in
                        weekChip(week: week)
                            .id(week)
                    }
                }
                .padding(.horizontal, 20)
                .padding(.vertical, 10)
            }
            .onAppear { proxy.scrollTo(selectedWeek, anchor: .center) }
            .onChange(of: selectedWeek) { _, week in
                withAnimation(.easeInOut(duration: 0.2)) {
                    proxy.scrollTo(week, anchor: .center)
                }
            }
        }
    }

    private func weekChip(week: Int) -> some View {
        let isSelected = week == selectedWeek
        let isCurrent = week == store.currentWeek
        return Button {
            withAnimation(.spring(response: 0.3, dampingFraction: 0.85)) {
                selectedWeek = week
            }
        } label: {
            VStack(spacing: 0) {
                Text("\(week)")
                    .font(.system(
                        size: 15, weight: isSelected ? .bold : .medium, design: .rounded
                    ))
                Text(isCurrent ? "本周" : "周")
                    .font(.system(size: 9))
            }
            .foregroundColor(isSelected ? .white : (isCurrent ? Theme.accent : Theme.secondary))
            .frame(width: 40, height: 44)
            .background(
                RoundedRectangle(cornerRadius: 11, style: .continuous)
                    .fill(
                        isSelected
                            ? AnyShapeStyle(Theme.accent)
                            : AnyShapeStyle(
                                isCurrent
                                    ? Theme.accent.opacity(0.12)
                                    : Theme.card.opacity(0.7)
                            )
                    )
            )
            .overlay(
                RoundedRectangle(cornerRadius: 11, style: .continuous)
                    .stroke(
                        isSelected
                            ? Color.clear
                            : (isCurrent ? Theme.accent.opacity(0.5) : Theme.hairline),
                        lineWidth: 0.6
                    )
            )
        }
        .buttonStyle(.plain)
    }

    // MARK: - Week grid

    /// One time slot of the grid. 中午 (period 13-14) sits between 3-4 and 5-6,
    /// so grid rows are not simply period pairs in numeric order.
    private struct PeriodBlock: Identifiable {
        let label: String
        let periods: ClosedRange<Int>
        var id: String { label }
        var startText: String {
            PeriodClock.text(minutes: PeriodClock.startMinutes(period: periods.lowerBound))
        }
    }

    private static let periodBlocks: [PeriodBlock] = [
        PeriodBlock(label: "1-2", periods: 1...2),
        PeriodBlock(label: "3-4", periods: 3...4),
        PeriodBlock(label: "中午", periods: 13...14),
        PeriodBlock(label: "5-6", periods: 5...6),
        PeriodBlock(label: "7-8", periods: 7...8),
        PeriodBlock(label: "9-10", periods: 9...10),
        PeriodBlock(label: "11-12", periods: 11...12)
    ]

    private let slotHeight: CGFloat = 62
    private let slotSpacing: CGFloat = 3
    private let timeColumnWidth: CGFloat = 38

    private var gridHeight: CGFloat {
        CGFloat(Self.periodBlocks.count) * slotHeight
            + CGFloat(Self.periodBlocks.count - 1) * slotSpacing
    }

    /// Today's weekday column, 0 when another week is being viewed.
    private var todayWeekday: Int {
        selectedWeek == store.currentWeek ? ScheduleStore.weekdayIndex(of: Date()) : 0
    }

    /// Period number -> grid row index.
    private func blockIndex(forPeriod period: Int) -> Int {
        switch period {
        case 13, 14:
            return 2
        default:
            let row = (max(period, 1) - 1) / 2
            return min(row <= 1 ? row : row + 1, Self.periodBlocks.count - 1)
        }
    }

    /// Courses sharing the same start row, merged into one block.
    private struct GridSlot: Identifiable {
        let id: String
        let startIndex: Int
        let span: Int
        let courses: [Course]
    }

    private func gridSlots(weekday: Int) -> [GridSlot] {
        let dayCourses = store.courses(week: selectedWeek, weekday: weekday)
        var grouped: [Int: [Course]] = [:]
        for course in dayCourses {
            grouped[blockIndex(forPeriod: course.startPeriod), default: []].append(course)
        }
        return grouped.keys.sorted().map { index in
            let items = (grouped[index] ?? []).sorted { $0.startMinutes < $1.startMinutes }
            let span = items.reduce(1) { partial, course in
                let last = blockIndex(forPeriod: max(course.startPeriod, course.endPeriod))
                return max(partial, min(last - index + 1, Self.periodBlocks.count - index))
            }
            return GridSlot(
                id: "\(weekday)-\(index)", startIndex: index,
                span: max(1, span), courses: items
            )
        }
    }

    private var gridView: some View {
        VStack(spacing: 5) {
            weekdayHeader
            HStack(alignment: .top, spacing: slotSpacing) {
                timeColumn
                ForEach(1...7, id: \.self) { weekday in
                    gridColumn(weekday: weekday)
                }
            }
        }
        .padding(.vertical, 10)
        .padding(.horizontal, 6)
        .background(Theme.card.opacity(0.55))
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .stroke(Theme.hairline, lineWidth: 0.6)
        )
    }

    private var weekdayHeader: some View {
        HStack(spacing: slotSpacing) {
            Color.clear.frame(width: timeColumnWidth, height: 1)
            ForEach(1...7, id: \.self) { weekday in
                VStack(spacing: 1) {
                    Text(weekdayNames[weekday - 1])
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundColor(weekday == todayWeekday ? Theme.accent : Theme.ink)
                    Text(dateLabel(weekday))
                        .font(.system(size: 9, design: .rounded))
                        .foregroundColor(
                            weekday == todayWeekday ? Theme.accent : Theme.secondary
                        )
                }
                .frame(maxWidth: .infinity)
            }
        }
        .padding(.bottom, 2)
    }

    private var timeColumn: some View {
        VStack(spacing: slotSpacing) {
            ForEach(Self.periodBlocks) { block in
                VStack(spacing: 0) {
                    Text(block.label)
                        .font(.system(size: 9, weight: .semibold, design: .rounded))
                        .foregroundColor(Theme.secondary)
                    Text(block.startText)
                        .font(.system(size: 8, design: .rounded))
                        .foregroundColor(Theme.secondary.opacity(0.75))
                }
                .frame(width: timeColumnWidth, height: slotHeight)
            }
        }
    }

    /// "12/29" under each weekday.
    private func dateLabel(_ weekday: Int) -> String {
        let cal = Calendar(identifier: .gregorian)
        let date = store.date(forWeek: selectedWeek, weekday: weekday)
        return "\(cal.component(.month, from: date))/\(cal.component(.day, from: date))"
    }

    private func gridColumn(weekday: Int) -> some View {
        let slots = gridSlots(weekday: weekday)
        let isToday = weekday == todayWeekday
        return ZStack(alignment: .top) {
            VStack(spacing: slotSpacing) {
                ForEach(Self.periodBlocks) { _ in
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .fill(isToday ? Theme.accent.opacity(0.07) : Theme.background.opacity(0.6))
                        .frame(height: slotHeight)
                }
            }
            ForEach(slots) { slot in
                VStack(spacing: 1) {
                    ForEach(slot.courses) { course in
                        Text(course.name)
                            .font(.system(size: 9, weight: .semibold))
                            .foregroundColor(Theme.ink)
                            .lineLimit(3)
                            .minimumScaleFactor(0.8)
                            .multilineTextAlignment(.center)
                        if !course.location.isEmpty {
                            Text(course.location)
                                .font(.system(size: 8))
                                .foregroundColor(Theme.ink.opacity(0.65))
                                .lineLimit(1)
                                .minimumScaleFactor(0.7)
                        }
                    }
                }
                .padding(.horizontal, 2)
                .padding(.vertical, 4)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
                .frame(
                    height: CGFloat(slot.span) * slotHeight
                        + CGFloat(slot.span - 1) * slotSpacing
                )
                .background(CoursePalette.color(for: slot.courses.first?.name ?? ""))
                .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                .contentShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                .onTapGesture {
                    if let course = slot.courses.first {
                        selectedCourse = course
                    }
                }
                .offset(y: CGFloat(slot.startIndex) * (slotHeight + slotSpacing))
            }
        }
        .frame(maxWidth: .infinity)
        .frame(height: gridHeight, alignment: .top)
    }

    private func daySection(weekday: Int) -> some View {
        let dayCourses = store.courses(week: selectedWeek, weekday: weekday)
        let date = store.date(forWeek: selectedWeek, weekday: weekday)
        let isToday = selectedWeek == store.currentWeek
            && weekday == ScheduleStore.weekdayIndex(of: Date())
        return GlassCard {
            VStack(alignment: .leading, spacing: 0) {
                HStack(spacing: 8) {
                    Text(weekdayNames[weekday - 1])
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundColor(isToday ? Theme.accent : Theme.ink)
                    Text(date.formatted(.dateTime.month().day()))
                        .font(.system(size: 12))
                        .foregroundColor(Theme.secondary)
                    if isToday {
                        Text("今天")
                            .font(.system(size: 10, weight: .medium))
                            .foregroundColor(.white)
                            .padding(.horizontal, 6)
                            .padding(.vertical, 1)
                            .background(Capsule().fill(Theme.accent))
                    }
                    Spacer()
                    if !dayCourses.isEmpty {
                        Text("\(dayCourses.count) 节课")
                            .font(.system(size: 11))
                            .foregroundColor(Theme.secondary)
                    }
                }
                .padding(.bottom, 8)
                if dayCourses.isEmpty {
                    Text(isToday ? "今天没有课，休息一下" : "这一天没有课")
                        .font(.system(size: 13))
                        .foregroundColor(Theme.secondary)
                        .padding(.vertical, 4)
                } else {
                    ForEach(Array(dayCourses.enumerated()), id: \.element.id) { index, course in
                        CourseRow(course: course)
                            .contentShape(Rectangle())
                            .onTapGesture { selectedCourse = course }
                        if index < dayCourses.count - 1 {
                            Divider().background(Theme.hairline)
                        }
                    }
                }
            }
            .padding(16)
        }
    }
}
