// What a table of matches shows, worked out from a grid's evaluation: one row
// per item of one category, with its match in every other category.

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
        /// The section where the match is or would go.
        var section: GridBlock?
    }

    /// One item of the category that leads, and its matches.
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

    /// The name of the category that leads, which heads the row names.
    var rowTitle: String
    /// Every item of that category.
    var rowChoices: [String]
    var rows: [Row]

    /// Every name that each column can hold, after its heading. The first column is the row names.
    var columns: [[String]] { [[rowTitle] + rowChoices] + (rows.first?.cells ?? []).map { [$0.category] + $0.choices } }

    var hasHelpMatches: Bool {
        rows.contains { $0.cells.contains(where: \.isFromHelp) }
    }

    /// `lead` is the category whose items are the rows. The others are the columns, in the puzzle's order.
    init(definition: GridDefinition, evaluation: GridEvaluation, lead: Int = 0) {
        let categories = definition.categories
        let first = categories.indices.contains(lead) ? categories[lead] : nil
        rowTitle = first?.name ?? ""
        rowChoices = first?.items ?? []
        rows = rowChoices.indices.map { index in
            let item = ItemRef(category: lead, item: index)
            let cells = categories.indices.filter { $0 != lead }.map { category in
                let match = evaluation.match(for: item, inCategory: category, itemCount: definition.itemCount)
                let other = match.map { ItemRef(category: category, item: $0) }
                return Cell(category: categories[category].name,
                            value: other.map { definition.name(of: $0) },
                            isFromHelp: other.map { evaluation.mark(at: CellAddress(item, $0)).isFromHelp } ?? false,
                            choices: categories[category].items,
                            square: other.map { CellAddress(item, $0) },
                            section: definition.section(of: CellAddress(item, ItemRef(category: category, item: 0))))
            }
            return Row(id: index, name: definition.name(of: item), cells: cells)
        }
    }
}
