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
        .preferredColorScheme(preferredScheme)
        .onAppear { applyWindowStyle() }
        .task { applyWindowStyle() }
        .onChange(of: appearanceMode) { _, _ in applyWindowStyle() }
    }

    private var preferredScheme: ColorScheme? {
        switch appearanceMode {
        case "dark": return .dark
        case "light": return .light
        default: return nil
        }
    }

    /// preferredColorScheme drives the SwiftUI hierarchy; overriding the
    /// window style as well keeps UIKit chrome (tab bar, status bar) and
    /// presented sheets on the same appearance.
    private func applyWindowStyle() {
        let style: UIUserInterfaceStyle
        switch appearanceMode {
        case "dark": style = .dark
        case "light": style = .light
        default: style = .unspecified
        }
        let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
        for window in scenes.flatMap({ $0.windows }) {
            window.overrideUserInterfaceStyle = style
        }
    }
}
