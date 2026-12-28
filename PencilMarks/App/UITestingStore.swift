// The store the walk-through tests start the app with. Debug builds only.

#if DEBUG
import Foundation
import SwiftData

/// What a walk-through test asked for in the app's launch arguments and environment.
@MainActor
enum UITestingStore {
    /// In memory, and empty at each start.
    static let inMemoryArgument = "-uiTestingInMemoryStore"
    /// The name of a store on disk, to start the app with again.
    static let fileKey = "UITESTING_STORE_FILE"
    /// Starts with what the store on disk and the app's settings already hold.
    static let keepArgument = "-uiTestingKeepStore"
    /// Saving a puzzle fails while its notes are exactly this.
    static let failingNotesKey = "UITESTING_FAILING_NOTES"

    private static var process: ProcessInfo { .processInfo }

    /// The store asked for, or nil when the app was started by a person.
    static func make() throws -> ModelContainer? {
        let file = process.environment[fileKey].map { URL.temporaryDirectory.appending(path: $0 + ".store") }
        guard file != nil || process.arguments.contains(inMemoryArgument) else { return nil }
        guard !process.arguments.contains(keepArgument) else { return try PuzzleStore.makeContainer(at: file) }
        // A test starts as a new person would.
        for key in [WholeGridLabels.key, WholeGridLabels.sectionKey, WholeGridLabels.titlesKey, ClueLines.key, RemovedSuggestions.storageKey, AppCloseWatcher.openPuzzleKey] {
            UserDefaults.standard.removeObject(forKey: key)
        }
        for ending in file == nil ? [] : ["", "-wal", "-shm"] {
            guard let part = file.map({ URL(filePath: $0.path() + ending) }) else { continue }
            if FileManager.default.fileExists(atPath: part.path()) { try FileManager.default.removeItem(at: part) }
        }
        let container = try PuzzleStore.makeContainer(inMemory: file == nil, at: file)
        try UITestingPuzzle.addIfAsked(to: container)
        return container
    }

    /// Saves like the app does, except when a test asked for a failure.
    static func save(_ context: ModelContext, notes: String) throws {
        if let failing = process.environment[failingNotesKey], notes == failing { throw CocoaError(.fileWriteOutOfSpace) }
        try context.save()
    }
}
#endif
