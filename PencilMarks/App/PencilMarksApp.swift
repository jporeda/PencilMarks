// The app's entry point: opens the SwiftData store and shows `RootView`.

import SwiftData
import SwiftUI

/// The Pencil Marks app.
@main
struct PencilMarksApp: App {
    @UIApplicationDelegateAdaptor private var closeWatcher: AppCloseWatcher
    private let container: Result<ModelContainer, Error>

    init() {
        container = Result {
            #if DEBUG
            if let container = try UITestingStore.make() { return container }
            #endif
            return try PuzzleStore.makeContainer()
        }
    }

    var body: some Scene {
        WindowGroup {
            switch container {
            case .success(let container):
                RootView()
                    .modelContainer(container)
            case .failure(let error):
                ContentUnavailableView("Pencil Marks couldn't open its saved puzzles",
                                       systemImage: "exclamationmark.triangle",
                                       description: Text(error.localizedDescription))
            }
        }
    }
}
