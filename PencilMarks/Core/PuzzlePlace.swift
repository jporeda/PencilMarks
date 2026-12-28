// Where the person is in a puzzle, saved so it opens there again.

import Foundation

/// The section, clue and square the person was last at, and when.
struct PuzzlePlace: Codable, Hashable, Sendable {
    var section: GridBlock
    /// The clue being read; nil when there are no clues, or all are done.
    var clueID: Clue.ID?
    /// The square last tapped.
    var square: CellAddress?
    /// When the person last did something here.
    var day: Date

    /// This place without anything the puzzle doesn't have. The section
    /// falls back to the grid's first, the clue to
    /// the first that isn't done, as done ones show only on All Clues.
    func fitted(to definition: GridDefinition, clues: [Clue]) -> PuzzlePlace {
        var place = self
        if !definition.blocks.contains(section), let first = definition.blocks.first { place.section = first }
        if let square, definition.section(of: square) == nil { place.square = nil }
        if !clues.contains(where: { $0.id == clueID && $0.state != .done }) {
            let after = clues.drop { $0.id != clueID }
            place.clueID = (after.first { $0.state != .done } ?? clues.first { $0.state != .done })?.id
        }
        return place
    }
}
