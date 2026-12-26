import SwiftUI
import UIKit

/// Grades: native parse attempt first, embedded portal page as fallback
/// (the grades list iframe path is not fully confirmed yet).
struct GradesView: View {
    @EnvironmentObject private var session: SessionStore
    @State private var grades: [GradeItem] = []
    @State private var isLoading = false
    @State private var useWebFallback = false
    @State private var errorMessage: String?

    var body: some View {
        VStack(spacing: 0) {
            HStack(alignment: .firstTextBaseline) {
                Text("成绩")
                    .font(.system(size: 28, weight: .semibold))
                    .foregroundColor(Theme.ink)
                Spacer()
                if useWebFallback {
                    Button("重试原生") { Task { await load() } }
                        .font(.system(size: 13, weight: .medium))
                        .foregroundColor(Theme.accent)
                }
            }
            .padding(.horizontal, 20)
            .padding(.top, 12)
            .padding(.bottom, 10)

            if useWebFallback {
                VStack(spacing: 0) {
                    Text("原生解析未成功，已打开教务成绩页（请在页面内查询）。")
                        .font(.system(size: 12))
                        .foregroundColor(Theme.secondary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.horizontal, 20)
                        .padding(.bottom, 8)
                    PortalWebView(
                        url: URL(string: "https://jw.gdsty.edu.cn/jsxsd/kscj/cjcx_frm")!
                    )
                    .padding(.bottom, 16)
                }
            } else {
                ScrollView {
                    VStack(spacing: 12) {
                        if let errorMessage {
                            GlassCard {
                                Label(errorMessage, systemImage: "exclamationmark.circle")
                                    .font(.system(size: 13))
                                    .foregroundColor(.orange)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                    .padding(14)
                            }
                        }
                        if grades.isEmpty && !isLoading {
                            GlassCard {
                                EmptyStateView(
                                    icon: "doc.text",
                                    title: "暂无成绩数据",
                                    message: "下拉刷新，或等期末成绩公布后再看。"
                                )
                            }
                        }

                        if !grades.isEmpty {
                            let scores = grades.compactMap { Double($0.score) }
                            let credits = grades.compactMap { Double($0.credit) }.reduce(0, +)
                            let average = scores.isEmpty ? 0 : scores.reduce(0, +) / Double(scores.count)
                            GlassCard {
                                HStack(spacing: 0) {
                                    VStack(spacing: 2) {
                                        Text(String(format: "%.1f", average))
                                            .font(.system(size: 22, weight: .semibold, design: .rounded))
                                            .foregroundColor(Theme.ink)
                                        Text("平均分").font(.system(size: 11)).foregroundColor(Theme.secondary)
                                    }
                                    .frame(maxWidth: .infinity)
                                    VStack(spacing: 2) {
                                        Text(String(format: "%.1f", credits))
                                            .font(.system(size: 22, weight: .semibold, design: .rounded))
                                            .foregroundColor(Theme.ink)
                                        Text("总学分").font(.system(size: 11)).foregroundColor(Theme.secondary)
                                    }
                                    .frame(maxWidth: .infinity)
                                    VStack(spacing: 2) {
                                        Text("\(grades.count)")
                                            .font(.system(size: 22, weight: .semibold, design: .rounded))
                                            .foregroundColor(Theme.ink)
                                        Text("课程门数").font(.system(size: 11)).foregroundColor(Theme.secondary)
                                    }
                                    .frame(maxWidth: .infinity)
                                }
                                .padding(16)
                            }
                        }
                        ForEach(grades) { grade in
                            GlassCard {
                                HStack(spacing: 12) {
                                    VStack(alignment: .leading, spacing: 3) {
                                        Text(grade.courseName)
                                            .font(.system(size: 15, weight: .medium))
                                            .foregroundColor(Theme.ink)
                                        Text([grade.semester, grade.courseNature,
                                              grade.credit.isEmpty ? "" : "\(grade.credit) 学分"]
                                            .filter { !$0.isEmpty }
                                            .joined(separator: " · "))
                                            .font(.system(size: 12))
                                            .foregroundColor(Theme.secondary)
                                    }
                                    Spacer()
                                    Text(grade.score.isEmpty ? "-" : grade.score)
                                        .font(.system(size: 18, weight: .semibold, design: .rounded))
                                        .foregroundColor(Theme.accent)
                                }
                                .padding(14)
                            }
                        }
                    }
                    .padding(.horizontal, 20)
                    .padding(.bottom, 24)
                }
                .refreshable { await load() }
                .overlay {
                    if isLoading && grades.isEmpty {
                        ProgressView()
                    }
                }
            }
        }
        .background(Theme.background)
        .task { if grades.isEmpty { await load() } }
    }

    private func load() async {
        isLoading = true
        errorMessage = nil
        defer { isLoading = false }
        do {
            grades = try await JWClient().fetchGrades()
            useWebFallback = false
        } catch is CancellationError {
            return
        } catch let error as JWError {
            if case .sessionExpired = error {
                session.markSessionExpired()
            } else {
                useWebFallback = true
                errorMessage = error.localizedDescription
            }
        } catch {
            useWebFallback = true
            errorMessage = error.localizedDescription
        }
    }
}

/// Exam schedule: sub-page path is not confirmed yet, so v1 embeds the
/// portal main page and lets the user open 考试安排查询 from the menu.
struct ExamView: View {
    var body: some View {
        VStack(spacing: 0) {
            HStack(alignment: .firstTextBaseline) {
                Text("考试安排")
                    .font(.system(size: 28, weight: .semibold))
                    .foregroundColor(Theme.ink)
                Spacer()
            }
            .padding(.horizontal, 20)
            .padding(.top, 12)
            .padding(.bottom, 6)
            Text("考试安排接口尚未确认，第一版在教务页面内查看：左侧菜单「考试报名 → 我的考试 → 考试安排查询」。")
                .font(.system(size: 12))
                .foregroundColor(Theme.secondary)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 20)
                .padding(.bottom, 8)
            PortalWebView(
                url: URL(string: "https://jw.gdsty.edu.cn/jsxsd/framework/xsMain.jsp")!
            )
            .padding(.bottom, 16)
        }
        .background(Theme.background)
    }
}

struct ProfileView: View {
    @EnvironmentObject private var session: SessionStore
    @EnvironmentObject private var store: ScheduleStore
    @AppStorage(NotificationManager.enabledKey) private var remindersEnabled = true
    @AppStorage(NotificationManager.leadMinutesKey) private var leadMinutes = 30
    @AppStorage("appearance.mode") private var appearanceMode: String = "system"
    @State private var showLogoutConfirm = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Text("我的")
                    .font(.system(size: 28, weight: .semibold))
                    .foregroundColor(Theme.ink)

                GlassCard {
                    VStack(alignment: .leading, spacing: 8) {
                        Label("广东生态工程职业学院", systemImage: "building.columns")
                        Label(
                            store.semester.isEmpty ? "教务系统已登录" : "\(store.semester) 学期 · 第 \(store.currentWeek) 周",
                            systemImage: "calendar"
                        )
                        Text("个人信息接口尚未确认，第一版不展示姓名学号；数据只保存在本机。")
                            .font(.system(size: 12))
                            .foregroundColor(Theme.secondary)
                    }
                    .font(.system(size: 14))
                    .foregroundColor(Theme.ink)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(16)
                }

                GlassCard {
                    VStack(alignment: .leading, spacing: 12) {
                        Text("外观主题")
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundColor(Theme.ink)
                        Picker("外观", selection: $appearanceMode) {
                            Text("跟随系统").tag("system")
                            Text("浅色").tag("light")
                            Text("深色").tag("dark")
                        }
                        .pickerStyle(.segmented)
                    }
                    .padding(16)
                }

                GlassCard {
                    VStack(alignment: .leading, spacing: 14) {
                        Text("上课提醒")
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundColor(Theme.ink)
                        Toggle("课前本地通知", isOn: $remindersEnabled)
                            .font(.system(size: 14))
                            .onChange(of: remindersEnabled) { _, _ in
                                Task { await NotificationManager.shared.reschedule(store: store) }
                            }
                        HStack {
                            Text("提前时间")
                                .font(.system(size: 14))
                            Spacer()
                            Picker("提前时间", selection: $leadMinutes) {
                                Text("15 分钟").tag(15)
                                Text("30 分钟").tag(30)
                                Text("45 分钟").tag(45)
                                Text("60 分钟").tag(60)
                            }
                            .pickerStyle(.menu)
                            .onChange(of: leadMinutes) { _, _ in
                                Task { await NotificationManager.shared.reschedule(store: store) }
                            }
                        }
                    }
                    .padding(16)
                }

                GlassCard {
                    VStack(alignment: .leading, spacing: 14) {
                        Text("生活服务")
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundColor(Theme.ink)
                        Button {
                            UIPasteboard.general.string = "完美校园"
                            if let url = URL(string: "weixin://") { UIApplication.shared.open(url) }
                        } label: {
                            HStack {
                                Label("电费缴纳 · 微信搜完美校园小程序", systemImage: "bolt.fill")
                                Spacer()
                                Image(systemName: "chevron.right")
                                    .foregroundColor(Theme.secondary)
                            }
                            .font(.system(size: 14))
                            .foregroundColor(Theme.ink)
                        }
                        Divider().background(Theme.hairline)
                        Button {
                            if let url = URL(string: "weixin://scanqrcode") {
                                UIApplication.shared.open(url)
                            }
                        } label: {
                            HStack {
                                Label("洗衣机 · 微信扫码胖乖生活", systemImage: "washer.fill")
                                Spacer()
                                Image(systemName: "chevron.right")
                                    .foregroundColor(Theme.secondary)
                            }
                            .font(.system(size: 14))
                            .foregroundColor(Theme.ink)
                        }
                        Divider().background(Theme.hairline)
                        Button {
                            if let url = URL(string: "weixin://scanqrcode") {
                                UIApplication.shared.open(url)
                            }
                        } label: {
                            HStack {
                                Label("热水 · 微信扫码一合物联小程序", systemImage: "drop.fill")
                                Spacer()
                                Image(systemName: "chevron.right")
                                    .foregroundColor(Theme.secondary)
                            }
                            .font(.system(size: 14))
                            .foregroundColor(Theme.ink)
                        }
                        Text("电费在完美校园微信/支付宝小程序缴纳（点电费会复制名称并打开微信，粘贴搜索）；洗衣机用微信扫码连接胖乖生活；热水用微信扫码打开一合物联小程序。")
                            .font(.system(size: 12))
                            .foregroundColor(Theme.secondary)
                    }
                    .padding(16)
                }

                GlassCard {
                    VStack(alignment: .leading, spacing: 12) {
                        Button {
                            Task { await store.refresh(session: session) }
                        } label: {
                            Label(
                                store.isLoading ? "刷新中…" : "立即刷新课表",
                                systemImage: "arrow.clockwise"
                            )
                            .font(.system(size: 14))
                            .foregroundColor(Theme.accent)
                        }
                        .disabled(store.isLoading)
                        Divider().background(Theme.hairline)
                        Button(role: .destructive) {
                            showLogoutConfirm = true
                        } label: {
                            Label("退出登录", systemImage: "rectangle.portrait.and.arrow.right")
                                .font(.system(size: 14))
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(16)
                }

                Text("广生态校园 1.0 · 数据来自学校教务系统，以老师通知为准。")
                    .font(.system(size: 11))
                    .foregroundColor(Theme.secondary)
            }
            .padding(.horizontal, 20)
            .padding(.top, 12)
            .padding(.bottom, 24)
        }
        .background(Theme.background)
        .confirmationDialog("退出登录？", isPresented: $showLogoutConfirm, titleVisibility: .visible) {
            Button("退出", role: .destructive) { session.logout() }
            Button("取消", role: .cancel) {}
        } message: {
            Text("将清除本机保存的教务登录会话，课表缓存保留。")
        }
    }
}


struct LifeView: View {
    private struct Item: Identifiable {
        let id = UUID()
        let name: String
        let desc: String
        let icon: String
        let action: () -> Void
    }
    private func open(_ string: String) {
        if let url = URL(string: string) { UIApplication.shared.open(url) }
    }
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Text("生活")
                    .font(.system(size: 28, weight: .semibold))
                    .foregroundColor(Theme.ink)
                Text("广东生态工程职业学院 · 校园生活服务")
                    .font(.system(size: 13))
                    .foregroundColor(Theme.secondary)
                ForEach(items) { item in
                    GlassCard {
                        HStack(spacing: 14) {
                            Image(systemName: item.icon)
                                .font(.system(size: 20))
                                .foregroundColor(Theme.accent)
                                .frame(width: 36, height: 36)
                            VStack(alignment: .leading, spacing: 3) {
                                Text(item.name)
                                    .font(.system(size: 15, weight: .semibold))
                                    .foregroundColor(Theme.ink)
                                Text(item.desc)
                                    .font(.system(size: 12))
                                    .foregroundColor(Theme.secondary)
                            }
                            Spacer()
                            Button("打开") { item.action() }
                                .font(.system(size: 13, weight: .medium))
                                .foregroundColor(Theme.accent)
                        }
                        .padding(16)
                    }
                }
            }
            .padding(.horizontal, 20)
            .padding(.top, 12)
            .padding(.bottom, 24)
        }
        .background(Theme.background)
    }
    private var items: [Item] {
        [
            Item(name: "电费 · 完美校园", desc: "微信/支付宝小程序缴电费", icon: "bolt.fill") {
                UIPasteboard.general.string = "完美校园"
                open("weixin://")
            },
            Item(name: "洗衣机 · 胖乖生活", desc: "微信扫一扫连接洗衣机", icon: "washer.fill") { open("weixin://scanqrcode") },
            Item(name: "热水 · 一合物联", desc: "微信扫一扫打开热水小程序", icon: "drop.fill") { open("weixin://scanqrcode") },
            Item(name: "取件码 · 拼多多", desc: "打开拼多多查看取件码", icon: "shippingbox.fill") { open("pinduoduo://") },
            Item(name: "学习通", desc: "课程、作业与签到", icon: "book.fill") { open("chaoxing://") },
            Item(name: "第二课堂", desc: "二课活动与学分", icon: "person.2.fill") { open("weixin://") },
            Item(name: "离校报备 · AIC", desc: "周末离校报备与审核状态", icon: "house.fill") {
                open("https://aic.gdsty.edu.cn/xsgl/xs/login/login.aspx")
            }
        ]
    }
}

struct GradesExamView: View {
    @State private var segment = 0
    var body: some View {
        VStack(spacing: 0) {
            Picker("成绩考试", selection: $segment) {
                Text("成绩").tag(0)
                Text("考试").tag(1)
            }
            .pickerStyle(.segmented)
            .padding(.horizontal, 20)
            .padding(.top, 12)
            .padding(.bottom, 4)
            if segment == 0 {
                GradesView()
            } else {
                ExamView()
            }
        }
        .background(Theme.background)
    }
}
