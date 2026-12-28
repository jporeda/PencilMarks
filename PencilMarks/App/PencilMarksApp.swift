// The app's entry point: opens the SwiftData store and shows `RootView`.

import SwiftData
import SwiftUI

/// The Pencil Marks app.
@main
struct PencilMarksApp: App {
    @UIApplicationDelegateAdaptor private var closeWatcher: AppCloseWatcher
    private let container: Result<ModelContainer, Error>

    init() {
        let inMemory = ProcessInfo.processInfo.arguments.contains("-uiTestingInMemoryStore")
        container = Result {
            let container = try PuzzleStore.makeContainer(inMemory: inMemory)
            #if DEBUG
            // Each walk-through starts as a new person would.
            if inMemory {
                for key in [WholeGridLabels.key, ClueLines.key, RemovedSuggestions.storageKey,
                            AppCloseWatcher.openPuzzleKey] { UserDefaults.standard.removeObject(forKey: key) }
            }
            if inMemory { try UITestingPuzzle.addIfAsked(to: container) }
            #endif
            return container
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
