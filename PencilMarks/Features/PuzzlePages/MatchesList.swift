// What the matches table says besides its rows: how many matches there are
// and which can't be put in a row yet.

import Foundation

/// The matches of a grid that the table's rows leave out, and their count.
struct MatchesList: Equatable {
    /// Matches the person marked.
    var ownCount = 0
    /// Matches added by help.
    var helpCount = 0
    /// Matches that no row shows. Mostly they are between two names that aren't both in the row of one name of the
    /// category that leads, for example "Lantern and Walnut". So the table with this list says the same whichever leads.
    var notPlaced: [CellAddress] = []

    init(definition: GridDefinition, evaluation: GridEvaluation, lead: Int = 0) {
        let count = definition.itemCount
        for square in evaluation.matches {
            if evaluation.mark(at: square).isFromHelp { helpCount += 1 } else { ownCount += 1 }
            let isInARow = (0..<count).contains { index in
                let item = ItemRef(category: lead, item: index)
                return [square.a, square.b].allSatisfy { name in
                    name == item || evaluation.match(for: item, inCategory: name.category, itemCount: count) == name.item
                }
            }
            if !isInARow { notPlaced.append(square) }
        }
    }

    /// The line above the table.
    var sentence: String {
        guard ownCount + helpCount > 0 else { return "No matches yet. They show here as you mark them." }
        let own = ownCount == 1 ? "1 match, marked by you." : "\(ownCount) matches, marked by you."
        let help = helpCount == 0 ? "" : " \(helpCount) more added by help."
        return own + help + (ownCount + helpCount == 1 ? " The app hasn't checked it." : " The app hasn't checked them.")
    }
}
