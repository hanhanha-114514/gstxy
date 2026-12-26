import SwiftUI

@main
struct GuangShengTaiCampusApp: App {
    @StateObject private var session = SessionStore()
    @StateObject private var store = ScheduleStore()

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(session)
                .environmentObject(store)
                .preferredColorScheme(.light)
        }
    }
}
