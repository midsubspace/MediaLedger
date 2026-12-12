import SwiftUI
import SwiftData

@main
struct MediaLedgerApp: App {
    var body: some Scene {
        WindowGroup { RootView() }
            .modelContainer(for: [MediaTitle.self, Ownership.self, ViewingEvent.self, Purchase.self])
    }
}
