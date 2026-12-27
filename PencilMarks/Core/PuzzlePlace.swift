// Where the person is in a puzzle, saved so it opens there again.

import Foundation

/// The section, clue and square the person was last at, and when.
struct PuzzlePlace: Codable, Hashable, Sendable {
    var section: GridBlock
    /// The clue being read; nil when there are no clues.
    var clueID: Clue.ID?
    /// The square last tapped.
    var square: CellAddress?
    /// When the person last did something here.
    var day: Date

    /// This place without anything the puzzle doesn't have. The section
    /// falls back to the grid's first, the clue to the first clue.
    func fitted(to definition: GridDefinition, clues: [Clue]) -> PuzzlePlace {
        var place = self
        if !definition.blocks.contains(section), let first = definition.blocks.first { place.section = first }
        if let square, definition.section(of: square) == nil { place.square = nil }
        if !clues.contains(where: { $0.id == clueID }) { place.clueID = clues.first?.id }
        return place
    }
}
