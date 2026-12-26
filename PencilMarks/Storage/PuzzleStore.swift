// Creates and deletes saved puzzles. With `PuzzleStore+Series.swift`, the
// one place that inserts into or deletes from the SwiftData store.

import Foundation
import SwiftData

/// A failure to read or write a saved puzzle, worded for the person.
struct PuzzleStoreError: LocalizedError {
    var message: String
    var errorDescription: String? { message }
}

/// Creates and deletes saved puzzles in one SwiftData context.
@MainActor
struct PuzzleStore {
    let context: ModelContext

    /// The schema every container for the app uses.
    static let schema = Schema([PuzzleRecord.self, SeriesRecord.self])

    /// A container for the app's store, or an in-memory one for tests and previews.
    static func makeContainer(inMemory: Bool = false) throws -> ModelContainer {
        try ModelContainer(for: schema,
                           configurations: ModelConfiguration(isStoredInMemoryOnly: inMemory))
    }

    /// Saves a new logic grid puzzle from a draft. The draft must have no
    /// `problems`. Given a series, the puzzle is put in it and its names
    /// are added to the series' lists in the same save.
    @discardableResult
    func createGridPuzzle(from draft: PuzzleDraft, in series: SeriesRecord? = nil) throws -> PuzzleRecord {
        let clean = draft.cleaned
        guard clean.problems.isEmpty else {
            throw PuzzleStoreError(message: "The puzzle isn't complete yet.")
        }
        let definition = GridDefinition(categories: clean.categories)
        let record = PuzzleRecord(title: clean.title, kind: .logicGrid)
        record.definitionData = try JSONEncoder().encode(definition)
        record.cluesData = try JSONEncoder().encode(clean.clueTexts.map { Clue(text: $0) })
        record.workData = try JSONEncoder().encode(GridWork())
        record.helpData = try JSONEncoder().encode(HelpSettings.none)
        record.summary = "\(definition.categories.count) categories, \(definition.itemCount) items each"
        if let series {
            record.seriesID = series.id
            try merge(definition.categories, into: series)
        }
        context.insert(record)
        try saveOrRollBack()
        return record
    }

    /// Adds the built-in sample puzzle to the library.
    @discardableResult
    func addSamplePuzzle() throws -> PuzzleRecord {
        try createGridPuzzle(from: SamplePuzzle.draft)
    }

    /// Deletes a puzzle and all the work on it.
    func delete(_ record: PuzzleRecord) throws {
        context.delete(record)
        try saveOrRollBack()
    }

    /// Saves the context. When saving fails the pending change is undone,
    /// so trying again cannot leave a second copy behind.
    func saveOrRollBack() throws {
        do {
            try context.save()
        } catch {
            context.rollback()
            throw error
        }
    }
}
