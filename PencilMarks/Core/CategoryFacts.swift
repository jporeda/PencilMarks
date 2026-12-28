// What the page about a category shows of each item: the values that are
// filled in for it in the puzzle's series. Pure data, no storage or UI.

import Foundation

/// One item of a category and its filled-in values.
struct CategoryFacts: Hashable, Sendable {
    struct Value: Hashable, Sendable {
        /// The property, such as "Age".
        let name: String
        let value: String
    }

    let item: String
    let values: [Value]

    /// Every item of a puzzle's category, in the puzzle's order. `list` is the
    /// series' category of that name, or nil; `date` is when the puzzle was made.
    static func list(of category: PuzzleCategory, in list: SeriesList?, puzzleFrom date: Date) -> [CategoryFacts] {
        category.items.map { item in
            guard let list, list.index(ofItem: item) != nil else { return CategoryFacts(item: item, values: []) }
            let properties = list.properties + list.archivedProperties(for: item, inPuzzleFrom: date)
            return CategoryFacts(item: item, values: properties.compactMap { property in
                list.value(of: property.id, for: item).map { Value(name: property.name, value: $0) }
            })
        }
    }

    /// The category the page opens at: the people, or the first.
    static func opening(in categories: [PuzzleCategory]) -> Int {
        categories.firstIndex { PropertySuggestions.isPeople($0.name) } ?? 0
    }
}
