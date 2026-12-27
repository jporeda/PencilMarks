// The line above the bottom bar of the puzzle screen: what just happened,
// and at most one button.

import Foundation

/// What the status row says.
struct PuzzleStatus: Hashable, Sendable {
    /// A bold first line, only on coming back to a puzzle.
    var title: String?
    var text: String
    var offer: PuzzleOffer?

    init(title: String? = nil, _ text: String, offer: PuzzleOffer? = nil) {
        self.title = title
        self.text = text
        self.offer = offer
    }
}

/// What the status row's button does.
enum PuzzleOffer: Hashable, Sendable {
    /// Crosses out the blank squares in a match's row and column.
    case crossOutOthers(of: CellAddress, count: Int)
    /// Clears the crosses left behind by a match that was cleared.
    case clearCrosses(of: CellAddress, count: Int)
    /// Clears the other matches in the row and column. `name` is what stays.
    case keepOnly(CellAddress, name: String)
    case doThisEveryTime
    case clearWrongMatches
    case markNotDone(Clue.ID)
    case bringBackClue
    case checkMarks
    case markAsFinished

    var title: String {
        switch self {
        case let .crossOutOthers(_, count): "Cross Out \(count) \(count == 1 ? "Other" : "Others")"
        case let .clearCrosses(_, count): count == 1 ? "Clear Its Cross" : "Clear Its \(count) Crosses"
        case let .keepOnly(_, name): "Keep Only \(name)"
        case .doThisEveryTime: "Do This Every Time"
        case .clearWrongMatches: "Clear Them"
        case .markNotDone: "Not Done"
        case .bringBackClue: "Bring It Back"
        case .checkMarks: "Check My Marks"
        case .markAsFinished: "Mark as Finished"
        }
    }
}
