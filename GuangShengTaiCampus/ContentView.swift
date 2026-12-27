import SwiftUI
import UIKit

struct ContentView: View {
    @EnvironmentObject private var session: SessionStore
    @EnvironmentObject private var store: ScheduleStore
    @State private var tab = 0
    @AppStorage("appearance.mode") private var appearanceMode: String = "system"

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
                    GradesExamView()
                        .tabItem { Label("成绩考试", systemImage: "doc.text") }
                        .tag(2)
                    LifeView()
                        .tabItem { Label("生活", systemImage: "leaf.fill") }
                        .tag(3)
                    ProfileView()
                        .tabItem { Label("我的", systemImage: "person.crop.circle") }
                        .tag(4)
                }
                .tint(Theme.accent)
                .task {
                    await store.refresh(session: session)
                }
            } else {
                LoginView()
            }
        }
        .preferredColorScheme(appearanceMode == "dark" ? .dark : appearanceMode == "light" ? .light : nil)
        .onAppear { applyAppearance() }
        .onChange(of: appearanceMode) { _, _ in applyAppearance() }
    }

    private func applyAppearance() {
        let style: UIUserInterfaceStyle = appearanceMode == "dark" ? .dark : appearanceMode == "light" ? .light : .unspecified
        for scene in UIApplication.shared.connectedScenes {
            guard let windowScene = scene as? UIWindowScene else { continue }
            for window in windowScene.windows {
                window.overrideUserInterfaceStyle = style
            }
        }
    }
}
