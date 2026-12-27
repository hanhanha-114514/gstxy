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
                        Label("剩余电费", systemImage: "bolt.fill")
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundColor(Theme.secondary)
                        Text(electricityBalance.isEmpty ? "未填写" : "¥\(electricityBalance)")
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
        .alert("剩余电费", isPresented: $showElectricityEdit) {
            TextField("例如 23.50", text: $electricityDraft)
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
            Text("完美校园有微信和支付宝小程序。点下面按钮会复制「完美校园」并打开对应 App，粘贴搜索进入缴费，查到余额后填在这里。")
        }
        .alert("取件码", isPresented: $showPickupEdit) {
            TextField("例如 3-2-5012 菜鸟驿站", text: $pickupDraft)
            Button("保存") { pickupCodesRaw = pickupDraft }
            Button("打开拼多多取件码") {
                if let url = URL(string: "pinduoduo://") { UIApplication.shared.open(url) }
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
    @AppStorage("schedule.viewMode") private var viewMode: String = "list"
    private let weekdayNames = ["周一", "周二", "周三", "周四", "周五", "周六", "周日"]

    var body: some View {
        VStack(spacing: 0) {
            header
            weekPicker
                Text("第\(selectedWeek)周 · 共\(store.courses.count)门课 · 有课名\(store.courses.filter { !$0.name.trimmingCharacters(in: .whitespaces).isEmpty }.count)门")
                .font(.system(size: 12))
                .foregroundColor(Theme.secondary)
                .padding(.horizontal, 20)
                .padding(.bottom, 6)
            if let error = store.errorMessage {
                Text(error)
                    .font(.system(size: 12))
                    .foregroundColor(.orange)
                    .padding(.horizontal, 20)
                    .padding(.bottom, 6)
            }
            Picker("视图", selection: $viewMode) {
                Text("列表").tag("list")
                Text("网格").tag("grid")
            }
            .pickerStyle(.segmented)
            .padding(.horizontal, 20)
            .padding(.bottom, 10)
            if viewMode == "grid" {
                ScrollView {
                    gridView
                        .padding(.horizontal, 12)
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
    }

    private var header: some View {
        HStack(alignment: .firstTextBaseline) {
            Text("课程表")
                .font(.system(size: 28, weight: .semibold))
                .foregroundColor(Theme.ink)
            Spacer()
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
                    .font(.system(size: 13, weight: .medium))
                    .foregroundColor(Theme.accent)
                }
            }
        }
        .padding(.horizontal, 20)
        .padding(.top, 12)
    }

    private var weekPicker: some View {
        ScrollViewReader { proxy in
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(1...max(store.totalWeeks, 1), id: \.self) { week in
                    Button {
                        withAnimation(.spring(response: 0.35, dampingFraction: 0.8)) {
                            selectedWeek = week
                        }
                    } label: {
                        Text("第\(week)周")
                            .font(.system(size: 13, weight: week == selectedWeek ? .semibold : .regular))
                            .foregroundColor(week == selectedWeek ? .white : Theme.secondary)
                            .frame(width: 34, height: 34)
                            .background(
                                Circle().fill(
                                    week == selectedWeek
                                        ? Theme.accent
                                        : Color.white.opacity(0.55)
                                )
                            )
                            .overlay(
                                Circle().stroke(
                                    week == store.currentWeek && week != selectedWeek
                                        ? Theme.accent.opacity(0.6) : Theme.hairline,
                                    lineWidth: 0.7
                                )
                            )
                    }
                    .id(week)
                }
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 12)
        }
        .onAppear { proxy.scrollTo(selectedWeek, anchor: .center) }
        .onChange(of: selectedWeek) { _, week in
            withAnimation { proxy.scrollTo(week, anchor: .center) }
        }
        }
    }

    /// Whole-week grid: rows are period blocks, columns Monday...Sunday.
    private var gridView: some View {
        let blocks: [(label: String, time: String, periods: ClosedRange<Int>)] = [
            ("1-2", "08:30\n09:50", 1...2), ("3-4", "10:20\n11:50", 3...4),
            ("5-6", "14:10\n15:40", 5...6), ("7-8", "16:00\n17:30", 7...8),
            ("9-10", "18:30\n20:00", 9...10), ("11-12", "20:10\n21:40", 11...12),
            ("中午", "12:20\n13:50", 13...14)
        ]
        let rowHeight: CGFloat = 72
        return VStack(spacing: 4) {
            HStack(spacing: 4) {
                Text("").frame(width: 44)
                ForEach(1...7, id: \.self) { weekday in
                    Text(String(weekdayNames[weekday - 1].suffix(1)))
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundColor(Theme.secondary)
                        .frame(maxWidth: .infinity)
                }
            }
            ForEach(Array(blocks.enumerated()), id: \.offset) { index, block in
                HStack(alignment: .top, spacing: 4) {
                    VStack(spacing: 1) {
                        Text(block.label).font(.system(size: 10, weight: .semibold))
                        Text(block.time).font(.system(size: 8))
                    }
                    .foregroundColor(Theme.secondary)
                    .frame(width: 44)
                    .padding(.top, 6)
                    ForEach(1...7, id: \.self) { weekday in
                        let day = store.courses(week: selectedWeek, weekday: weekday)
                        let starting = day.filter { block.periods.contains($0.startPeriod) }
                        let continuing = day.contains {
                            $0.startPeriod < block.periods.lowerBound
                                && $0.endPeriod >= block.periods.lowerBound
                        }
                        ZStack(alignment: .top) {
                            if starting.isEmpty && !continuing {
                                RoundedRectangle(cornerRadius: 8, style: .continuous)
                                    .fill(Color.white.opacity(0.35))
                                    .frame(height: rowHeight)
                            }
                            VStack(spacing: 3) {
                                ForEach(starting) { course in
                                    let span = max(1, blocks.filter {
                                        $0.periods.lowerBound >= block.periods.lowerBound
                                            && $0.periods.lowerBound <= course.endPeriod
                                    }.count)
                                    VStack(spacing: 2) {
                                        Text(course.name)
                                            .font(.system(size: 10, weight: .medium))
                                            .foregroundColor(Theme.ink)
                                            .multilineTextAlignment(.center)
                                        if !course.location.isEmpty {
                                            Text(course.location)
                                                .font(.system(size: 8))
                                                .foregroundColor(Theme.secondary)
                                                .multilineTextAlignment(.center)
                                        }
                                        Text(course.timeRangeText)
                                            .font(.system(size: 8))
                                            .foregroundColor(Theme.secondary)
                                    }
                                    .frame(maxWidth: .infinity)
                                    .frame(height: rowHeight * CGFloat(span) + CGFloat(span - 1) * 4 - 12)
                                    .padding(.vertical, 6)
                                    .padding(.horizontal, 2)
                                    .background(Theme.accent.opacity(0.12))
                                    .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                                }
                            }
                        }
                        .frame(maxWidth: .infinity)
                        .frame(height: rowHeight)
                    }
                }
            }
        }
    }

    private func daySection(weekday: Int) -> some View {
        let dayCourses = store.courses(week: selectedWeek, weekday: weekday)
        let date = store.date(forWeek: selectedWeek, weekday: weekday)
        let isToday = selectedWeek == store.currentWeek
            && weekday == ScheduleStore.weekdayIndex(of: Date())
        return GlassCard {
            VStack(alignment: .leading, spacing: 0) {
                HStack {
                    Text(weekdayNames[weekday - 1])
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundColor(isToday ? Theme.accent : Theme.ink)
                    Text(date.formatted(.dateTime.month().day()))
                        .font(.system(size: 12))
                        .foregroundColor(Theme.secondary)
                    if isToday {
                        Text("今天")
                            .font(.system(size: 10, weight: .medium))
                            .foregroundColor(Theme.accent)
                    }
                    Spacer()
                }
                .padding(.bottom, 6)
                if dayCourses.isEmpty {
                    Text("无课")
                        .font(.system(size: 13))
                        .foregroundColor(Theme.secondary)
                        .padding(.vertical, 6)
                } else {
                    ForEach(Array(dayCourses.enumerated()), id: \.element.id) { index, course in
                        CourseRow(course: course)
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
