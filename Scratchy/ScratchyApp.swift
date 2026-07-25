import SwiftUI
import WidgetKit

@main
struct ScratchyApp: App {
    var body: some Scene {
        WindowGroup {
            ContentView()
                .onAppear {
                    #if DEBUG
                    Doc.selfCheck()
                    #endif
                }
        }
    }
}

@MainActor @Observable
final class Store {
    var doc = Doc.load()

    init() {
        pull()
        NotificationCenter.default.addObserver(
            forName: NSUbiquitousKeyValueStore.didChangeExternallyNotification,
            object: NSUbiquitousKeyValueStore.default,
            queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated { self?.pull() }
        }
    }

    /// Take iCloud's copy if it's newer than ours, then drop anything expired.
    func pull() {
        if let cloud = Doc.fromCloud(), cloud.updated > doc.updated { doc = cloud }
        doc.expire()
        doc.save()
    }

    func edit(_ text: String) {
        doc.apply(text)
        doc.save()
    }

    /// Leaving the app is the moment sync and the widget need to be right.
    func flush() {
        doc.push()
        WidgetCenter.shared.reloadAllTimelines()
    }
}
