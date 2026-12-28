// Prepares search. The store is read through a context of its own, away
// from the main thread. Every action saves at once, so that context sees
// everything the screens do.

import Foundation
import SwiftData

extension PuzzleStore {
    /// Reads and prepares everything search looks in, off the main thread.
    /// Cancel the task to stop. Ask again after a save; an index doesn't follow changes.
    func searchIndex() async throws -> SearchIndex {
        try await Self.searchIndex(of: context.container)
    }

    @concurrent private nonisolated static func searchIndex(of container: ModelContainer) async throws -> SearchIndex {
        try Task.checkCancellation()
        return try SearchIndex(SearchSource(in: ModelContext(container)))
    }
}

extension SearchSource {
    /// A copy of the text in a store. Marks and history are not read.
    init(in context: ModelContext) throws {
        let records = try LibraryRecords(in: context)
        self.init(library: records.contents)
        for puzzle in records.puzzles {
            puzzleTexts[puzzle.id] = StoredText(notes: puzzle.notes, clues: puzzle.cluesData, statements: puzzle.statementsData,
                                                  definition: puzzle.definitionData)
        }
        for series in records.series { seriesLists[series.id] = series.listsData }
    }
}
