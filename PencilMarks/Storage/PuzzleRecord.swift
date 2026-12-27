// The saved form of one puzzle. Kind-specific parts are stored as encoded
// data so new puzzle kinds can be added without changing the stored shape.

import Foundation
import SwiftData

/// One saved puzzle and the person's work on it. Screens read the simple
/// fields for lists; all editing goes through `PuzzleStore` and `GridPuzzleSession`.
@Model
final class PuzzleRecord {
    var id: UUID = UUID()
    var title: String = ""
    /// A `PuzzleKind` raw value.
    var kindRaw: String = PuzzleKind.logicGrid.rawValue
    var createdAt: Date = Date()
    /// When the puzzle or the work on it last changed.
    var updatedAt: Date = Date()
    /// The person has marked the puzzle as finished.
    var isFinished: Bool = false
    /// The person's free-form notes.
    var notes: String = ""
    /// The puzzle's `Clue` list, JSON encoded.
    var cluesData: Data = Data()
    /// The puzzle's shape, JSON encoded. For a logic grid: a `GridDefinition`.
    var definitionData: Data = Data()
    /// The person's work, JSON encoded. For a logic grid: a `GridWork`.
    var workData: Data = Data()
    /// The puzzle's `HelpSettings`, JSON encoded.
    var helpData: Data = Data()
    /// The clues as the app made them, JSON encoded `MadeClue`s. Empty list
    /// for a puzzle typed in or scanned; nil for one saved before the app
    /// kept them. Holds no answer. Written once, when the puzzle is made.
    var madeCluesData: Data?
    /// Where the person was, a JSON encoded `PuzzlePlace`; nil until they open it.
    var placeData: Data?
    /// A short description for lists, such as "4 categories, 5 items each".
    var summary: String = ""
    /// The `SeriesRecord` this puzzle belongs to, or nil for none. Set
    /// only through `PuzzleStore`.
    var seriesID: UUID?

    init(title: String, kind: PuzzleKind) {
        self.title = title
        self.kindRaw = kind.rawValue
    }

    /// The puzzle's kind, or nil when it was saved by a newer version of
    /// the app with a kind this version does not know.
    var kind: PuzzleKind? { PuzzleKind(rawValue: kindRaw) }
}
