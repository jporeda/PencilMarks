// Creates saved puzzles. With its extensions, the one place that inserts
// into or deletes from the SwiftData store.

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
    static let schema = Schema([PuzzleRecord.self, SeriesRecord.self, FolderRecord.self, TagRecord.self])

    /// A container for the app's store, or an in-memory one for tests and
    /// previews. The store is kept in the person's private iCloud when the
    /// app has a CloudKit container and they are signed in; otherwise only
    /// on the device. A store that can't be opened with iCloud opens without.
    /// Given a file, the store is there and never in iCloud, for tests that start the app again.
    static func makeContainer(inMemory: Bool = false, at file: URL? = nil) throws -> ModelContainer {
        if let file {
            return try ModelContainer(for: schema, configurations: ModelConfiguration(url: file, cloudKitDatabase: .none))
        }
        if inMemory {
            return try ModelContainer(for: schema, configurations: ModelConfiguration(isStoredInMemoryOnly: true, cloudKitDatabase: .none))
        }
        do {
            return try ModelContainer(for: schema, configurations: ModelConfiguration(cloudKitDatabase: .automatic))
        } catch {
            return try ModelContainer(for: schema, configurations: ModelConfiguration(cloudKitDatabase: .none))
        }
    }

    /// Saves a new logic grid puzzle from a draft. The draft must have no
    /// `problems`. Given a series, the puzzle is put in it and its names
    /// are added to the series' lists in the same save. `made` is the clues
    /// as data for a puzzle the app made, one for each of the draft's clue
    /// texts; without it the puzzle can't be checked. `folderID` puts it in
    /// a folder of the series; a folder that is gone or archived counts as none.
    @discardableResult
    func createGridPuzzle(from draft: PuzzleDraft, in series: SeriesRecord? = nil, folderID: UUID? = nil,
                          made: [GridClue] = []) throws -> PuzzleRecord {
        let folder = try folderID.flatMap { try openFolder(withID: $0, in: series) }
        let record = try insertGridPuzzle(from: draft, in: series, made: made)
        record.folderID = folder?.id
        try saveOrRollBack()
        return record
    }

    /// Does what `createGridPuzzle` does, without saving.
    func insertGridPuzzle(from draft: PuzzleDraft, in series: SeriesRecord?, made: [GridClue]) throws -> PuzzleRecord {
        let clean = draft.cleaned
        guard clean.problems.isEmpty else {
            throw PuzzleStoreError(message: "The puzzle isn't complete yet.")
        }
        let definition = GridDefinition(categories: clean.categories)
        let record = PuzzleRecord(title: clean.title, kind: .logicGrid)
        record.definitionData = try JSONEncoder().encode(definition)
        let clues = clean.clueTexts.map { Clue(text: $0) }
        record.cluesData = try JSONEncoder().encode(clues)
        // Clue data that doesn't line up with the texts is worse than none.
        let madeClues = made.count == clues.count
            ? zip(clues, made).map { MadeClue(id: $0.id, clue: $1, text: $0.text) } : []
        record.madeCluesData = try JSONEncoder().encode(madeClues)
        record.workData = try JSONEncoder().encode(GridWork())
        record.helpData = try JSONEncoder().encode(HelpSettings.none)
        record.summary = "\(definition.categories.count) categories, \(definition.itemCount) items each"
        if let series {
            record.seriesID = series.id
            try merge(definition.categories, into: series)
        }
        context.insert(record)
        return record
    }

    /// Adds the built-in sample puzzle to the library.
    @discardableResult
    func addSamplePuzzle() throws -> PuzzleRecord {
        try createGridPuzzle(from: SamplePuzzle.draft)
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
