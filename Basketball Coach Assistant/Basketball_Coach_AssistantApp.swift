import SwiftUI

@main
struct Basketball_Coach_AssistantApp: App {
    @State private var store: PlayStore

    init() {
        #if DEBUG
        // UI tests start as a first launch.
        if ProcessInfo.processInfo.arguments.contains("-resetPlays") {
            try? FileManager.default.removeItem(at: PlayStore.defaultURL)
            for key in Settings.all { UserDefaults.standard.removeObject(forKey: key) }
        }
        #endif
        _store = State(initialValue: PlayStore())
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(store)
        }
    }
}
