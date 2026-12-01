import SwiftUI

@main
struct ChordEarApp: App {
    @StateObject private var store = SettingsStore()
    @StateObject private var engine = TrainingEngine()

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(store)
                .environmentObject(engine)
        }
    }
}
