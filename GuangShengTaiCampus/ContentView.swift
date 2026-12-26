import SwiftUI

struct ContentView: View {
    @EnvironmentObject private var session: SessionStore
    @EnvironmentObject private var store: ScheduleStore
    @State private var tab = 0

    var body: some View {
        Group {
            if session.isLoggedIn {
                // Native TabView: on iOS 26 this is Apple's Liquid Glass
                // tab bar automatically (built with the iOS 26 SDK).
                TabView(selection: $tab) {
                    TodayView()
                        .tabItem { Label("今日", systemImage: "sun.max") }
                        .tag(0)
                    WeekView()
                        .tabItem { Label("课程", systemImage: "calendar") }
                        .tag(1)
                    GradesView()
                        .tabItem { Label("成绩", systemImage: "doc.text") }
                        .tag(2)
                    ExamView()
                        .tabItem { Label("考试", systemImage: "pencil.and.list.clipboard") }
                        .tag(3)
                    ProfileView()
                        .tabItem { Label("我的", systemImage: "person.crop.circle") }
                        .tag(4)
                }
                .tint(Theme.accent)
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
