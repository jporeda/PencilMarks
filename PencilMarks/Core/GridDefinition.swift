// The shape of a logic grid puzzle: its categories, their items, and how
// the classic staircase grid is laid out. Pure data, no storage or UI.

import Foundation

/// One category of a logic grid puzzle (for example "Suspect") and its items.
struct PuzzleCategory: Codable, Hashable, Identifiable, Sendable {
    var id: UUID
    var name: String
    var items: [String]

    init(id: UUID = UUID(), name: String, items: [String]) {
        self.id = id
        self.name = name
        self.items = items
    }
}

/// One item of one category, by position: `category` indexes
/// `GridDefinition.categories`, `item` indexes that category's `items`.
struct ItemRef: Codable, Hashable, Sendable {
    var category: Int
    var item: Int
}

/// One square of the grid: the pairing of two items from different
/// categories. `a` always belongs to the lower-numbered category, so the
/// same pairing always makes the same address.
struct CellAddress: Codable, Hashable, Sendable {
    let a: ItemRef
    let b: ItemRef

    /// Makes the address for two items. The two items must be from
    /// different categories; the order they are given in does not matter.
    init(_ first: ItemRef, _ second: ItemRef) {
        if first.category <= second.category {
            a = first
            b = second
        } else {
            a = second
            b = first
        }
    }
}

/// One block of the staircase grid: every pairing of the items of
/// `rowCategory` (down the side) with the items of `columnCategory` (across the top).
struct GridBlock: Codable, Hashable, Sendable {
    var rowCategory: Int
    var columnCategory: Int

    /// The square in this block at a row item and a column item.
    func address(rowItem: Int, columnItem: Int) -> CellAddress {
        CellAddress(ItemRef(category: rowCategory, item: rowItem),
                    ItemRef(category: columnCategory, item: columnItem))
    }
}

/// A logic grid puzzle's categories. Every category has the same number of items.
struct GridDefinition: Codable, Hashable, Sendable {
    var categories: [PuzzleCategory]

    /// How many categories a puzzle may have.
    static let categoryCountRange = 3...6
    /// How many items each category may have.
    static let itemCountRange = 3...8

    /// Items per category (0 when there are no categories).
    var itemCount: Int { categories.first?.items.count ?? 0 }

    /// Categories shown across the top of the staircase, left to right:
    /// the second category through the last.
    var columnCategories: [Int] {
        categories.count < 2 ? [] : Array(1..<categories.count)
    }

    /// Categories shown down the side of the staircase, top to bottom:
    /// the first category, then the last category back to the third.
    var rowCategories: [Int] {
        guard categories.count >= 2 else { return [] }
        return [0] + Array((2..<categories.count).reversed())
    }

    /// Whether the staircase has a block where a row category meets a column category.
    func hasBlock(rowCategory: Int, columnCategory: Int) -> Bool {
        rowCategory == 0 || columnCategory < rowCategory
    }

    /// Every block of the staircase, row by row from the top.
    var blocks: [GridBlock] {
        rowCategories.flatMap { row in
            columnCategories
                .filter { hasBlock(rowCategory: row, columnCategory: $0) }
                .map { GridBlock(rowCategory: row, columnCategory: $0) }
        }
    }

    /// The name of an item, or an empty string when the reference is out of range.
    func name(of ref: ItemRef) -> String {
        guard categories.indices.contains(ref.category),
              categories[ref.category].items.indices.contains(ref.item) else { return "" }
        return categories[ref.category].items[ref.item]
    }
}
