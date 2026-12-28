// Saving a made puzzle: like a typed one, but numbered when the library
// already has its title.

import Foundation
import SwiftData

extension PuzzleStore {
    /// Saves a made puzzle and its clues as data, in no series.
    @discardableResult
    func createMadePuzzle(from puzzle: GeneratedPuzzle) throws -> PuzzleRecord {
        let titles = try context.fetch(FetchDescriptor<PuzzleRecord>()).map(\.title)
        var numbered = puzzle.draft
        numbered.title = MadeTitle.unique(puzzle.draft.title, among: titles)
        return try createGridPuzzle(from: numbered, made: puzzle.clues)
    }

    /// Saves a puzzle made from a series in it, titled with the series' name
    /// and the first number no puzzle has, archived ones included.
    @discardableResult
    func createMadePuzzle(from puzzle: GeneratedPuzzle, in series: SeriesRecord, folderID: UUID? = nil) throws -> PuzzleRecord {
        let titles = try context.fetch(FetchDescriptor<PuzzleRecord>()).map(\.title)
        var numbered = puzzle.draft
        numbered.title = MadeTitle.numbered(series.title, among: titles)
        return try createGridPuzzle(from: numbered, in: series, folderID: folderID, made: puzzle.clues)
    }
}
