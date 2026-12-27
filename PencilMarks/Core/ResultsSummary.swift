// What the results table shows, worked out from a grid's evaluation: one row
// per item of the first category, with its match in every other category.

import Foundation

/// The settled matches of a logic grid, ready to lay out and to read aloud.
struct ResultsSummary: Equatable {
    /// One row item's match in one other category.
    struct Cell: Equatable {
        var category: String
        /// The matched item, or nil when it is not settled.
        var value: String?
        /// True when help, not the person, made the match.
        var isFromHelp: Bool
        /// Every item that could go here; the column is as wide as the longest.
        var choices: [String]
        /// The square the match is in, or nil when it is not settled.
        var square: CellAddress?
    }

    /// One item of the first category and its matches.
    struct Row: Equatable, Identifiable {
        var id: Int
        var name: String
        var cells: [Cell]

        /// For example "Ada: Room Library, Time not settled".
        var spoken: String {
            let parts = cells.map { cell in
                let value = cell.value ?? "not settled"
                return "\(cell.category) \(value)" + (cell.isFromHelp ? " (added by help)" : "")
            }
            return "\(name): " + parts.joined(separator: ", ")
        }
    }

    /// The first category's name, which heads the row names.
    var rowTitle: String
    /// Every item of the first category.
    var rowChoices: [String]
    var rows: [Row]

    var hasHelpMatches: Bool {
        rows.contains { $0.cells.contains(where: \.isFromHelp) }
    }

    init(definition: GridDefinition, evaluation: GridEvaluation) {
        let first = definition.categories.first
        rowTitle = first?.name ?? ""
        rowChoices = first?.items ?? []
        rows = rowChoices.indices.map { index in
            let item = ItemRef(category: 0, item: index)
            let cells = definition.columnCategories.map { category in
                let match = evaluation.match(for: item, inCategory: category,
                                             itemCount: definition.itemCount)
                let other = match.map { ItemRef(category: category, item: $0) }
                return Cell(category: definition.categories[category].name,
                            value: other.map { definition.name(of: $0) },
                            isFromHelp: other.map { evaluation.mark(at: CellAddress(item, $0)).isFromHelp } ?? false,
                            choices: definition.categories[category].items,
                            square: other.map { CellAddress(item, $0) })
            }
            return Row(id: index, name: definition.name(of: item), cells: cells)
        }
    }
}
