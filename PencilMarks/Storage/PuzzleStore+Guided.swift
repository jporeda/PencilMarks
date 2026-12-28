// Saves a puzzle that was put together from photos: what it adds to its
// series and the puzzle itself, in one save.

import Foundation
import SwiftData

extension PuzzleStore {
    /// Saves a puzzle from the guided photo import with everything it adds to its series: new
    /// categories, items, values and drawings. All of it is saved together, or nothing is.
    ///
    /// The series is found by its id, and its categories are taken as they are now, not as
    /// they were when the photos were read, so what another device added since stays. When
    /// the series now says something else than the pages and the person hasn't chosen, this
    /// throws `GuidedSaveProblem.differences` and changes nothing.
    @discardableResult
    func saveGuidedPuzzle(_ work: GuidedImport, inSeriesWithID id: UUID) throws -> PuzzleRecord {
        guard let record = try series(withID: id) else {
            throw PuzzleStoreError(message: "The series isn't there any more, so the puzzle can't be saved in it.")
        }
        let before = try record.series()
        let (series, draft) = try work.applied(to: before)
        if let problem = series.problem { throw problem }
        let lists = try JSONEncoder().encode(series.lists)
        let folder = try work.folderID.flatMap { try openFolder(withID: $0, in: record) }

        // Only this series is put back when the puzzle can't be made, as with two items that
        // turn out to be one in the series: a rollback would also undo what else waits in the context.
        let old = (lists: record.listsData, updated: record.updatedAt, isSetUp: record.isSetUp)
        let puzzle: PuzzleRecord
        do {
            if series != before {
                record.listsData = lists
                record.updatedAt = Date()
            }
            puzzle = try insertGridPuzzle(from: draft, in: record, made: [])
        } catch {
            record.listsData = old.lists
            record.updatedAt = old.updated
            record.isSetUp = old.isSetUp
            throw error
        }
        puzzle.folderID = folder?.id
        try saveOrRollBack()
        return puzzle
    }

    /// What the newest puzzle of a series, by the date it was made, offers a new one; nil when
    /// the series has no puzzle, the newest can't be read, or the series has none of its categories.
    func lastPuzzleChoices(inSeriesWithID id: UUID) throws -> LastPuzzleChoices? {
        guard let record = try series(withID: id) else { return nil }
        let newest = try puzzles(in: record).max { ($0.createdAt, $0.id.uuidString) < ($1.createdAt, $1.id.uuidString) }
        guard let newest, let definition = try? JSONDecoder().decode(GridDefinition.self, from: newest.definitionData) else { return nil }
        let choices = LastPuzzleChoices(title: newest.title, categories: definition.categories, in: try record.series())
        return choices.choices.isEmpty ? nil : choices
    }
}
