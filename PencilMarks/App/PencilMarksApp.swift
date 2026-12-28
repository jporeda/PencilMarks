// The app's entry point: opens the SwiftData store, notes whether it is in
// iCloud, and shows `RootView`.

import SwiftData
import SwiftUI

/// The Pencil Marks app.
@main
struct PencilMarksApp: App {
    @UIApplicationDelegateAdaptor private var closeWatcher: AppCloseWatcher
    private let store: Result<OpenedStore, Error>
    /// Whether the store is in iCloud, for the home screen's Options.
    private let cloud: CloudStatus

    init() {
        store = Result {
            #if DEBUG
            if let container = try UITestingStore.make() { return OpenedStore(container: container, cloud: .none) }
            #endif
            return try PuzzleStore.open()
        }
        cloud = CloudStatus(store: (try? store.get())?.cloud ?? .none)
    }

    var body: some Scene {
        WindowGroup {
            switch store {
            case .success(let store):
                RootView()
                    .modelContainer(store.container)
                    .environment(cloud)
                    // Asks iCloud away from the main thread, and again when the person signs in or out.
                    .task { await cloud.follow() }
            case .failure(let error):
                ContentUnavailableView("Pencil Marks couldn't open its saved puzzles",
                                       systemImage: "exclamationmark.triangle",
                                       description: Text(error.localizedDescription))
            }
        }
    }
}
