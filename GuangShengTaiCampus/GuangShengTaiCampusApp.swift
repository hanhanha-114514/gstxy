import SwiftUI

@main
struct GuangShengTaiCampusApp: App {
    @StateObject private var session = SessionStore()
    @StateObject private var store = ScheduleStore()
    @AppStorage("appearance.mode") private var appearanceMode: String = "system"

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(session)
                .environmentObject(store)
                .preferredColorScheme(preferredScheme)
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
