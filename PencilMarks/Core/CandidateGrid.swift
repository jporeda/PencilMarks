// The solver's working grid: for every item, which items of each other
// category may still go with it. Puzzles are made and graded on it; it
// never shows or changes the person's own marks.

import Foundation

/// Which pairings are still possible, as one bit per item.
///
/// Stored as one flat array of K x N x K masks: one for each item against
/// each category. A pairing is held twice, once from each of its two
/// items, and every change keeps the two in step.
struct CandidateGrid: Sendable {
    let shape: GridShape
    /// True once some item has nothing left to go with in some category.
    private(set) var isContradictory: Bool
    /// Pairings removed so far, each counted once.
    private(set) var removedCount: Int
    private var masks: [UInt8]

    /// A grid with every pairing possible. An unsupported shape gives a
    /// contradictory grid that holds nothing.
    init(shape: GridShape) {
        self.shape = shape
        removedCount = 0
        isContradictory = !shape.isSupported
        let count = shape.categoryCount * shape.itemCount * shape.categoryCount
        masks = shape.isSupported ? Array(repeating: Self.fullMask(shape.itemCount), count: count) : []
    }

    /// One bit for each of `itemCount` items.
    static func fullMask(_ itemCount: Int) -> UInt8 {
        UInt8(truncatingIfNeeded: (1 << itemCount) - 1)
    }

    /// One bit for each item of a category.
    var full: UInt8 { Self.fullMask(shape.itemCount) }

    /// Items of `category` that may still go with `ref`, one bit per item.
    /// Zero when either is out of range or `category` is ref's own.
    func candidates(of ref: ItemRef, in category: Int) -> UInt8 {
        guard shape.contains(ref), (0..<shape.categoryCount).contains(category),
              category != ref.category, !masks.isEmpty else { return 0 }
        return mask(ref.category, ref.item, category)
    }

    /// `candidates` without range checks, for the rules' inner loops.
    func mask(_ category: Int, _ item: Int, _ other: Int) -> UInt8 {
        masks[(category * shape.itemCount + item) * shape.categoryCount + other]
    }

    /// Removes one pairing. Returns whether anything changed.
    @discardableResult
    mutating func exclude(_ a: ItemRef, _ b: ItemRef) -> Bool {
        guard shape.contains(a), shape.contains(b), !masks.isEmpty else { return false }
        return remove(a.category, a.item, b.category, b.item)
    }

    /// Keeps only `mask` among ref's candidates in `category`. Returns whether anything changed.
    @discardableResult
    mutating func restrict(_ ref: ItemRef, in category: Int, to mask: UInt8) -> Bool {
        guard shape.contains(ref), (0..<shape.categoryCount).contains(category),
              !masks.isEmpty else { return false }
        return keep(ref.category, ref.item, category, mask)
    }

    /// Candidate positions in the ordered category: `candidates` for other
    /// items, the item's own bit for an item of that category.
    func positions(of ref: ItemRef, orderedBy category: Int) -> UInt8 {
        ref.category == category ? UInt8(1) << ref.item : candidates(of: ref, in: category)
    }

    /// Like restrict, for positions; contradiction if an ordered item's own bit is not in `mask`.
    @discardableResult
    mutating func restrictPositions(of ref: ItemRef, orderedBy category: Int, to mask: UInt8) -> Bool {
        guard ref.category == category else { return restrict(ref, in: category, to: mask) }
        guard mask & (UInt8(1) << ref.item) == 0, !isContradictory else { return false }
        isContradictory = true
        return true
    }

    /// `exclude` without range checks. Nothing happens inside one category.
    @discardableResult
    mutating func remove(_ category: Int, _ item: Int, _ other: Int, _ otherItem: Int) -> Bool {
        guard category != other else { return false }
        let first = (category * shape.itemCount + item) * shape.categoryCount + other
        let bit = UInt8(1) << otherItem
        guard masks[first] & bit != 0 else { return false }
        let second = (other * shape.itemCount + otherItem) * shape.categoryCount + category
        masks[first] &= ~bit
        masks[second] &= ~(UInt8(1) << item)
        removedCount += 1
        if masks[first] == 0 || masks[second] == 0 { isContradictory = true }
        return true
    }

    /// `restrict` without range checks.
    @discardableResult
    mutating func keep(_ category: Int, _ item: Int, _ other: Int, _ allowed: UInt8) -> Bool {
        guard category != other else { return false }
        var dropped = mask(category, item, other) & ~allowed
        guard dropped != 0 else { return false }
        while dropped != 0 {
            remove(category, item, other, dropped.trailingZeroBitCount)
            dropped &= dropped - 1
        }
        return true
    }

    /// Every item has exactly one candidate in every other category. With
    /// the grid rules settled, that is one consistent answer.
    var isSolved: Bool {
        let pairs = shape.categoryCount * (shape.categoryCount - 1) / 2
        return !isContradictory && removedCount == pairs * shape.itemCount * (shape.itemCount - 1)
    }

    /// The answer when solved, else nil.
    var solution: GridSolution? {
        guard isSolved else { return nil }
        return GridSolution(items: (0..<shape.categoryCount).map { category in
            (0..<shape.itemCount).map { item in
                category == 0 ? item : mask(0, item, category).trailingZeroBitCount
            }
        })
    }
}
