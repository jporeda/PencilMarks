// The grid as the person meets it: one section (block) at a time, with
// rows and columns, and the names of sections and squares.

import Foundation

extension CellAddress: Comparable {
    /// Section by section, then row by row, so lists of squares always
    /// come out in the same order.
    static func < (left: CellAddress, right: CellAddress) -> Bool {
        (left.a.category, left.b.category, left.a.item, left.b.item)
            < (right.a.category, right.b.category, right.a.item, right.b.item)
    }

    /// Whether the squares are different squares in one row or column of one section.
    func sharesLine(with other: CellAddress) -> Bool {
        self != other && a.category == other.a.category && b.category == other.b.category
            && (a == other.a || b == other.b)
    }
}

extension GridBlock {
    /// Whether the square is in this section.
    func contains(_ square: CellAddress) -> Bool {
        (rowCategory == square.a.category && columnCategory == square.b.category)
            || (rowCategory == square.b.category && columnCategory == square.a.category)
    }

    /// The squares a finger crosses in a straight slide, the start first.
    /// The slide stays in the start's row or column, whichever it went
    /// further along. Just the start when the end is in another section.
    func run(from start: CellAddress, to end: CellAddress) -> [CellAddress] {
        guard contains(start), contains(end) else { return [start] }
        let (row, column) = position(of: start)
        let (endRow, endColumn) = position(of: end)
        if abs(endColumn - column) >= abs(endRow - row) {
            return Self.steps(from: column, to: endColumn).map { address(rowItem: row, columnItem: $0) }
        }
        return Self.steps(from: row, to: endRow).map { address(rowItem: $0, columnItem: column) }
    }

    private func position(of square: CellAddress) -> (row: Int, column: Int) {
        square.a.category == rowCategory ? (square.a.item, square.b.item) : (square.b.item, square.a.item)
    }

    private static func steps(from start: Int, to end: Int) -> [Int] {
        Array(stride(from: start, through: end, by: start <= end ? 1 : -1))
    }
}

/// A way to go from one section of the staircase to the one beside it.
enum SectionDirection: CaseIterable, Sendable {
    case up, down, left, right
}

extension GridDefinition {
    /// The section beside another in the staircase, or nil at its edge.
    func section(_ direction: SectionDirection, of section: GridBlock) -> GridBlock? {
        let rows = rowCategories, columns = columnCategories
        guard var row = rows.firstIndex(of: section.rowCategory),
              var column = columns.firstIndex(of: section.columnCategory) else { return nil }
        switch direction {
        case .up: row -= 1
        case .down: row += 1
        case .left: column -= 1
        case .right: column += 1
        }
        guard rows.indices.contains(row), columns.indices.contains(column) else { return nil }
        let next = GridBlock(rowCategory: rows[row], columnCategory: columns[column])
        return blocks.contains(next) ? next : nil
    }

    /// The section a square is in, or nil when it is not of this grid.
    func section(of square: CellAddress) -> GridBlock? {
        guard has(square.a), has(square.b) else { return nil }
        return blocks.first { $0.contains(square) }
    }

    private func has(_ ref: ItemRef) -> Bool {
        categories.indices.contains(ref.category) && categories[ref.category].items.indices.contains(ref.item)
    }

    /// For example "Cakes and Rooms": what is down the side, then across the top.
    func sectionName(_ section: GridBlock) -> String {
        guard categories.indices.contains(section.rowCategory),
              categories.indices.contains(section.columnCategory) else { return "" }
        return "\(categories[section.rowCategory].name) and \(categories[section.columnCategory].name)"
    }

    /// For example "Dot and Study".
    func pairName(_ square: CellAddress) -> String {
        "\(name(of: square.a)) and \(name(of: square.b))"
    }

    /// The other squares of a square's row and column in its section.
    func lineMates(of square: CellAddress) -> [CellAddress] {
        let others = 0..<itemCount
        return others.filter { $0 != square.b.item }
            .map { CellAddress(square.a, ItemRef(category: square.b.category, item: $0)) }
            + others.filter { $0 != square.a.item }
            .map { CellAddress(ItemRef(category: square.a.category, item: $0), square.b) }
    }

    /// How many matches a full grid has.
    var matchesNeeded: Int { blocks.count * itemCount }
}

extension GridEvaluation {
    /// Every square that shows a match, in order.
    var matches: [CellAddress] {
        cells.filter { $0.value.mark == .yes }.keys.sorted()
    }

    /// How many squares of a section show a match.
    func matchCount(in section: GridBlock) -> Int {
        cells.filter { $0.value.mark == .yes && section.contains($0.key) }.count
    }
}
