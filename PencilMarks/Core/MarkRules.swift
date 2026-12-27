// What marking a square leads to: which squares a match can cross out, and
// which crosses and matches go when a match is cleared.

import Foundation

/// The three ways to mark at the bottom of the puzzle screen.
enum MarkTool: String, CaseIterable, Sendable {
    case cross, match, clear

    var title: String {
        switch self {
        case .cross: "Cross"
        case .match: "Match"
        case .clear: "Clear"
        }
    }
}

/// The rules around a match.
enum MarkRules {
    /// The blank squares in a match's row and column.
    static func blankOthers(around match: CellAddress, in evaluation: GridEvaluation,
                            definition: GridDefinition) -> [CellAddress] {
        definition.lineMates(of: match).filter { evaluation.mark(at: $0).mark == .blank }
    }

    /// The person's other matches in a match's row and column.
    static func otherMatches(around match: CellAddress, in marks: [CellAddress: CellMark],
                             definition: GridDefinition) -> [CellAddress] {
        definition.lineMates(of: match).filter { marks[$0] == .yes }
    }

    /// The person's crosses in the rows and columns of matches that are
    /// gone, which no match still in the grid explains.
    static func unexplainedCrosses(around gone: [CellAddress], in marks: [CellAddress: CellMark],
                                   keeping matches: [CellAddress],
                                   definition: GridDefinition) -> [CellAddress] {
        let candidates = Set(gone.flatMap { definition.lineMates(of: $0) }.filter { marks[$0] == .no })
        return candidates.filter { cross in !matches.contains { $0.sharesLine(with: cross) } }.sorted()
    }

    /// Whether the last three changes each crossed out one square, all in
    /// one row or column: someone who may not know a slide does it.
    static func isCrossingOneByOne(_ history: [GridChange]) -> Bool {
        let last = history.suffix(3)
        guard last.count == 3, last.allSatisfy({
            $0.action == .mark && $0.squares.count == 1 && $0.squares[0].to == .no
        }) else { return false }
        let squares = last.map { $0.squares[0].address }
        let first = squares[0]
        return squares.allSatisfy { $0.a == first.a && $0.b.category == first.b.category }
            || squares.allSatisfy { $0.b == first.b && $0.a.category == first.a.category }
    }
}
