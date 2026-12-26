// A clue of a made logic grid puzzle as data (not as a sentence), and the
// size of the grid it belongs to.

import Foundation

/// How many categories a grid has and how many items each one holds.
struct GridShape: Hashable, Sendable {
    let categoryCount: Int
    let itemCount: Int

    init(categoryCount: Int, itemCount: Int) {
        self.categoryCount = categoryCount
        self.itemCount = itemCount
    }

    /// Both counts are inside GridDefinition's ranges.
    var isSupported: Bool {
        GridDefinition.categoryCountRange.contains(categoryCount)
            && GridDefinition.itemCountRange.contains(itemCount)
    }

    /// Whether the reference names an item of this grid.
    func contains(_ ref: ItemRef) -> Bool {
        (0..<categoryCount).contains(ref.category) && (0..<itemCount).contains(ref.item)
    }
}

/// One clue as data. Items are positions (ItemRef), never names.
/// In the three comparison cases `orderedBy` is the index of the ordered
/// category; its items are in ascending order, item 0 lowest.
enum GridClue: Hashable, Sendable, Codable {
    /// The two items belong together.
    case same(ItemRef, ItemRef)
    /// The two items do not belong together.
    case different(ItemRef, ItemRef)
    /// `subject` belongs with at least one of the two options.
    case either(subject: ItemRef, ItemRef, ItemRef)
    /// No two of these items belong together.
    case allDifferent([ItemRef])
    /// `first`'s position in the ordered category is lower than `second`'s.
    case before(ItemRef, ItemRef, orderedBy: Int)
    /// position(second) - position(first) == steps, steps >= 1.
    case exactly(ItemRef, ItemRef, steps: Int, orderedBy: Int)
    /// The two positions differ by exactly 1.
    case adjacent(ItemRef, ItemRef, orderedBy: Int)

    /// Every item the clue names, in the order it names them.
    var items: [ItemRef] {
        switch self {
        case let .same(a, b), let .different(a, b): return [a, b]
        case let .either(subject, b, c): return [subject, b, c]
        case let .allDifferent(list): return list
        case let .before(a, b, _), let .adjacent(a, b, _): return [a, b]
        case let .exactly(a, b, _, _): return [a, b]
        }
    }

    /// The ordered category of a comparison clue; nil for the other kinds.
    var orderedCategory: Int? {
        switch self {
        case let .before(_, _, category), let .adjacent(_, _, category): return category
        case let .exactly(_, _, _, category): return category
        case .same, .different, .either, .allDifferent: return nil
        }
    }

    /// Every reference is in range and the clue is well formed: `same` and
    /// `different` name two categories; an `either` option is never in the
    /// subject's category and the options differ; `allDifferent` has 2 or
    /// more items, none twice; a comparison names two different items, not
    /// both in the ordered category, with `steps` in 1...N-1.
    func isValid(in shape: GridShape) -> Bool {
        guard items.allSatisfy(shape.contains) else { return false }
        switch self {
        case let .same(a, b), let .different(a, b):
            return a.category != b.category
        case let .either(subject, b, c):
            return b.category != subject.category && c.category != subject.category && b != c
        case let .allDifferent(list):
            return list.count >= 2 && Set(list).count == list.count
        case let .before(a, b, category), let .adjacent(a, b, category):
            return Self.isComparison(a, b, orderedBy: category, in: shape)
        case let .exactly(a, b, steps, category):
            return Self.isComparison(a, b, orderedBy: category, in: shape)
                && (1..<shape.itemCount).contains(steps)
        }
    }

    private static func isComparison(_ a: ItemRef, _ b: ItemRef, orderedBy category: Int,
                                     in shape: GridShape) -> Bool {
        (0..<shape.categoryCount).contains(category) && a != b
            && !(a.category == category && b.category == category)
    }
}
