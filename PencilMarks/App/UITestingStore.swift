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
    /// "puzzles" or "series": marks those the test asked for as saved by a newer version of the app.
    static let newerVersionKey = "UITESTING_NEWER_VERSION"
    /// "unreadable": a moment after a puzzle opens, another device saves a change to it that can't be read.
    static let otherDeviceKey = "UITESTING_OTHER_DEVICE"

    private static var process: ProcessInfo { .processInfo }

    /// The store asked for, or nil when the app was started by a person.
    static func make() throws -> ModelContainer? {
        let file = process.environment[fileKey].map { URL.temporaryDirectory.appending(path: $0 + ".store") }
        guard file != nil || process.arguments.contains(inMemoryArgument) else { return nil }
        guard !process.arguments.contains(keepArgument) else { return try PuzzleStore.makeContainer(at: file) }
        // A test starts as a new person would.
        for key in [WholeGridLabels.key, WholeGridLabels.earlierKey, WholeGridLabels.sectionKey, WholeGridLabels.titlesKey, NameAngles.topKey, NameAngles.sideKey, ClueLines.key, Appearance.key, RemovedSuggestions.storageKey, AppCloseWatcher.openPuzzleKey] {
            UserDefaults.standard.removeObject(forKey: key)
        }
        for ending in file == nil ? [] : ["", "-wal", "-shm"] {
            guard let part = file.map({ URL(filePath: $0.path() + ending) }) else { continue }
            if FileManager.default.fileExists(atPath: part.path()) { try FileManager.default.removeItem(at: part) }
        }
        let container = try PuzzleStore.makeContainer(inMemory: file == nil, at: file)
        try UITestingPuzzle.addIfAsked(to: container)
        try markNewerIfAsked(in: container.mainContext)
        return container
    }

    private static func markNewerIfAsked(in context: ModelContext) throws {
        guard let what = process.environment[newerVersionKey] else { return }
        if what == "puzzles" {
            for puzzle in try context.fetch(FetchDescriptor<PuzzleRecord>()) { puzzle.formatVersion = StoredFormat.current + 1 }
        } else if what == "series" {
            for series in try context.fetch(FetchDescriptor<SeriesRecord>()) { series.formatVersion = StoredFormat.current + 1 }
        }
        try context.save()
    }

    /// Does what iCloud does when another device saved the open puzzle: writes
    /// it through a context of its own, here with marks this version can't read.
    static func changeFromOtherDeviceIfAsked(to puzzleID: UUID, in container: ModelContainer) {
        guard process.environment[otherDeviceKey] == "unreadable" else { return }
        Task {
            try? await Task.sleep(for: .seconds(2))
            let other = ModelContext(container)
            guard let puzzle = try? other.fetch(FetchDescriptor<PuzzleRecord>(predicate: #Predicate { $0.id == puzzleID })).first else { return }
            puzzle.workData = Data("another version's marks".utf8)
            puzzle.updatedAt = Date().addingTimeInterval(1)
            try? other.save()
        }
    }

    /// Saves like the app does, except when a test asked for a failure.
    static func save(_ context: ModelContext, notes: String) throws {
        if let failing = process.environment[failingNotesKey], notes == failing { throw CocoaError(.fileWriteOutOfSpace) }
        try context.save()
    }
}
#endif
