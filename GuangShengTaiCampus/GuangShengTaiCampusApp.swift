import SwiftUI

@main
struct GuangShengTaiCampusApp: App {
    @StateObject private var session = SessionStore()
    @StateObject private var store = ScheduleStore()
    @AppStorage("appearance.mode") private var appearanceMode: String = "system"
    @State private var showSplash = true

    var body: some Scene {
        WindowGroup {
            ZStack {
                ContentView()
                    .environmentObject(session)
                    .environmentObject(store)
                    .preferredColorScheme(preferredScheme)

                if showSplash {
                    SplashView()
                        .transition(.opacity)
                        .zIndex(1)
                }
            }
            .onAppear {
                guard showSplash else { return }
                DispatchQueue.main.asyncAfter(deadline: .now() + 1.7) {
                    withAnimation(.easeInOut(duration: 0.45)) {
                        showSplash = false
                    }
                }
            }
        }
    }

    private var preferredScheme: ColorScheme? {
        switch appearanceMode {
        case "dark": return .dark
        case "light": return .light
        default: return nil
        }
    }
}
