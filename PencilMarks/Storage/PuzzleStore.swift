// Creates saved puzzles. With its extensions, the one place that inserts
// into or deletes from the SwiftData store.

import Foundation
import OSLog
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
    static let schema = Schema([PuzzleRecord.self, SeriesRecord.self, FolderRecord.self, TagRecord.self, SeriesPhotoRecord.self])

    /// For what goes wrong with the store. Never anything the person typed.
    nonisolated static let log = Logger(subsystem: "app.pencilmarks.PencilMarks", category: "store")

    /// An in-memory container for tests and previews, or one in a file for
    /// tests that start the app again. Neither is ever in iCloud. With
    /// neither asked for, the app's own store (see `open`).
    static func makeContainer(inMemory: Bool = false, at file: URL? = nil) throws -> ModelContainer {
        if let file {
            return try ModelContainer(for: schema, configurations: ModelConfiguration(url: file, cloudKitDatabase: .none))
        }
        if inMemory {
            return try ModelContainer(for: schema, configurations: ModelConfiguration(isStoredInMemoryOnly: true, cloudKitDatabase: .none))
        }
        return try open().container
    }

    /// Opens the app's store, and says whether it is in iCloud. It is kept
    /// in the person's private iCloud when the build has a CloudKit
    /// container; `CloudStatus` then says whether they are signed in. A
    /// store that can't be opened with iCloud opens on the device only, and
    /// the reason is logged. Tests give their own `cloud` and `make`.
    static func open(cloud: ModelConfiguration = ModelConfiguration(cloudKitDatabase: .automatic),
                     make: (ModelConfiguration) throws -> ModelContainer = { try ModelContainer(for: schema, configurations: $0) })
    throws -> OpenedStore {
        let local = ModelConfiguration(cloudKitDatabase: .none)
        // A build signed without iCloud names no container.
        guard let name = cloud.cloudKitContainerIdentifier else {
            return OpenedStore(container: try make(local), cloud: .none)
        }
        do {
            return OpenedStore(container: try make(cloud), cloud: .container(name))
        } catch {
            let reason = error as NSError
            log.error("The store didn't open with iCloud, so it is on this device only: \(reason.domain, privacy: .public) \(reason.code, privacy: .public)")
            return OpenedStore(container: try make(local), cloud: .failed)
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
        let clues = Clue.inOrder(clean.clueTexts.map(Clue.init(line:)))
        try record.setClues(clues)
        // Clue data that doesn't line up with the texts is worse than none.
        let madeClues = made.count == clues.count(where: { $0.kind == .clue })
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

    /// Throws, in words for the person, when a newer version of the app
    /// saved this series: saving it here would lose what that version added.
    func checkCanChange(_ series: SeriesRecord) throws {
        if series.isFromNewerVersion { throw PuzzleStoreError(message: StoredFormat.seriesMessage) }
    }

    /// The same for a puzzle whose series is to change.
    func checkCanMove(_ puzzle: PuzzleRecord) throws {
        if puzzle.isFromNewerVersion { throw PuzzleStoreError(message: StoredFormat.puzzleMoveMessage) }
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
