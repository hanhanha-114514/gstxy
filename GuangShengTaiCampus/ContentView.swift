import SwiftUI

struct ContentView: View {
    @EnvironmentObject private var session: SessionStore
    @EnvironmentObject private var store: ScheduleStore
    @State private var tab = 0

    private let tabs: [LiquidTabBar.Item] = [
        .init(id: 0, title: "今日", icon: "sun.max"),
        .init(id: 1, title: "课程", icon: "calendar"),
        .init(id: 2, title: "成绩", icon: "doc.text"),
        .init(id: 3, title: "考试", icon: "pencil.and.list.clipboard"),
        .init(id: 4, title: "我的", icon: "person.crop.circle")
    ]

    var body: some View {
        Group {
            if session.isLoggedIn {
                ZStack(alignment: .bottom) {
                    Theme.background.ignoresSafeArea()
                    Group {
                        switch tab {
                        case 0: TodayView()
                        case 1: WeekView()
                        case 2: GradesView()
                        case 3: ExamView()
                        default: ProfileView()
                        }
                    }
                    LiquidTabBar(items: tabs, selection: $tab)
                        .padding(.bottom, 10)
                }
                .task {
                    if store.courses.isEmpty {
                        await store.refresh(session: session)
                    }
                }
            } else {
                LoginView()
            }
        }
    }
}
