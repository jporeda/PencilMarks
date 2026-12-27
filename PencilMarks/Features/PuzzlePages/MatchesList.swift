// What the matches table says besides its rows: how many matches there are
// and which can't be put in a row yet.

import Foundation

/// The matches of a grid that the table's rows leave out, and their count.
struct MatchesList: Equatable {
    /// Matches the person marked.
    var ownCount = 0
    /// Matches added by help.
    var helpCount = 0
    /// Matches between two names that aren't both in the row of one name of
    /// the first category, for example "Lantern and Walnut".
    var notPlaced: [CellAddress] = []

    init(definition: GridDefinition, evaluation: GridEvaluation) {
        for square in evaluation.matches {
            if evaluation.mark(at: square).isFromHelp { helpCount += 1 } else { ownCount += 1 }
            if square.a.category != 0, !Self.isPlaced(square, definition: definition, evaluation: evaluation) {
                notPlaced.append(square)
            }
        }
    }

    /// The line above the table.
    var sentence: String {
        guard ownCount + helpCount > 0 else { return "No matches yet. They show here as you mark them." }
        let own = ownCount == 1 ? "1 match, marked by you." : "\(ownCount) matches, marked by you."
        let help = helpCount == 0 ? "" : " \(helpCount) more added by help."
        return own + help + (ownCount + helpCount == 1 ? " The app hasn't checked it." : " The app hasn't checked them.")
    }

    /// Whether one name of the first category has both of the square's names.
    private static func isPlaced(_ square: CellAddress, definition: GridDefinition,
                                 evaluation: GridEvaluation) -> Bool {
        let first = evaluation.match(for: square.a, inCategory: 0, itemCount: definition.itemCount)
        let second = evaluation.match(for: square.b, inCategory: 0, itemCount: definition.itemCount)
        return first != nil && first == second
    }
}

/// Fitting a name on two lines without breaking a word.
enum TwoLineName {
    /// The name with a line break at the space that leaves the two lines
    /// most alike in length, or as it is when it has no space.
    static func split(_ name: String) -> String {
        let words = name.split(separator: " ")
        guard words.count > 1 else { return name }
        let options = (1..<words.count).map { (words[..<$0].joined(separator: " "), words[$0...].joined(separator: " ")) }
        let best = options.min { max($0.0.count, $0.1.count) < max($1.0.count, $1.1.count) }
        return best.map { "\($0.0)\n\($0.1)" } ?? name
    }
}
