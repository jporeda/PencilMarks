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
    @Environment(\.scenePhase) private var scenePhase
    @AppStorage(SavedSetting.appearance) private var appearance = Appearance.usual

    init() {
        store = Result {
            #if DEBUG
            if let container = try UITestingStore.make() { return OpenedStore(container: container, cloud: .none) }
            #endif
            return try PuzzleStore.open()
        }
        cloud = CloudStatus(store: (try? store.get())?.cloud ?? .none)
        removeGuidedWorkOfDeletedSeries()
    }

    /// A series deleted here or on another device takes its unfinished photo puzzle with it.
    private func removeGuidedWorkOfDeletedSeries() {
        guard case .success(let store) = store else { return }
        GuidedImportModels.removeWorkOfDeletedSeries(context: store.container.mainContext)
    }

    var body: some Scene {
        WindowGroup {
            Group {
                switch store {
                case .success(let store):
                    RootView()
                        .modelContainer(store.container)
                        .environment(cloud)
                        // Asks iCloud away from the main thread, and again when the person signs in or out.
                        .task { await cloud.follow() }
                        .onChange(of: scenePhase) { _, phase in
                            if phase == .background { removeGuidedWorkOfDeletedSeries() }
                        }
                case .failure(let error):
                    ContentUnavailableView("Pencil Marks couldn't open its saved puzzles",
                                           systemImage: "exclamationmark.triangle",
                                           description: Text(error.localizedDescription))
                }
            }
            // Sheets, pages over the screen and menus follow it too.
            .preferredColorScheme(appearance.colorScheme)
        }
    }
}
