// Saving a made puzzle: like a typed one, but numbered when the library
// already has its title.

import Foundation
import SwiftData

extension PuzzleStore {
    /// Saves a generated draft as a new puzzle, in no series.
    @discardableResult
    func createMadePuzzle(from draft: PuzzleDraft) throws -> PuzzleRecord {
        let titles = try context.fetch(FetchDescriptor<PuzzleRecord>()).map(\.title)
        var numbered = draft
        numbered.title = MadeTitle.unique(draft.title, among: titles)
        return try createGridPuzzle(from: numbered)
    }
}
