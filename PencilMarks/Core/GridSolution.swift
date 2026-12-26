// A complete answer to a logic grid puzzle, and whether a clue is true of it.
// Used while a puzzle is being made and when the solver reports its answers.

import Foundation

/// A complete answer. `items[c][e]` is the item of category `c` that goes
/// with item `e` of category 0, so `items[0] == [0, 1, ..., N-1]`.
struct GridSolution: Hashable, Sendable {
    let items: [[Int]]

    init(items: [[Int]]) {
        self.items = items
    }

    /// The item of `category` that goes with `ref` (ref.item itself when it
    /// is ref's own category). -1 when either is out of range.
    func partner(of ref: ItemRef, in category: Int) -> Int {
        if category == ref.category { return ref.item }
        guard items.indices.contains(category), let row = row(of: ref),
              items[category].indices.contains(row) else { return -1 }
        return items[category][row]
    }

    /// Whether the clue is true in this answer. False when the clue names
    /// something this answer does not have.
    func holds(_ clue: GridClue) -> Bool {
        let rows = clue.items.map(row(of:))
        guard !rows.contains(nil) else { return false }
        switch clue {
        case .same:
            return rows[0] == rows[1]
        case .different:
            return rows[0] != rows[1]
        case .either:
            return rows[0] == rows[1] || rows[0] == rows[2]
        case .allDifferent:
            return Set(rows).count == rows.count
        case let .before(a, b, category):
            return gap(from: a, to: b, orderedBy: category).map { $0 >= 1 } ?? false
        case let .exactly(a, b, steps, category):
            return gap(from: a, to: b, orderedBy: category) == steps
        case let .adjacent(a, b, category):
            return gap(from: a, to: b, orderedBy: category).map { abs($0) == 1 } ?? false
        }
    }

    /// Which item of category 0 the item goes with; nil when out of range.
    private func row(of ref: ItemRef) -> Int? {
        guard items.indices.contains(ref.category) else { return nil }
        return items[ref.category].firstIndex(of: ref.item)
    }

    /// Position of `second` minus position of `first` in the ordered category.
    private func gap(from first: ItemRef, to second: ItemRef, orderedBy category: Int) -> Int? {
        let low = partner(of: first, in: category)
        let high = partner(of: second, in: category)
        guard low >= 0, high >= 0 else { return nil }
        return high - low
    }
}
