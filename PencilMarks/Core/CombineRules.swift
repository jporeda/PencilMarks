// The three rules of the hard level. Each one compares two lines of the
// solver's grid, or a clue with a line it does not name.

import Foundation

/// The hard rules. With `firstOnly` a rule stops at the first place it
/// removes anything (for counting steps); without it, it works through
/// the whole grid. Each returns whether anything changed.
enum CombineRules {
    /// The subject of an `either` clue goes with one of the two options,
    /// so in any other category it can only have what one of them can have.
    static func eitherThroughThird(_ clue: GridClue, on grid: inout CandidateGrid,
                                   firstOnly: Bool) -> Bool {
        guard case let .either(subject, b, c) = clue else { return false }
        var changed = false
        for category in 0..<grid.shape.categoryCount where category != subject.category {
            let allowed = grid.positions(of: b, orderedBy: category)
                | grid.positions(of: c, orderedBy: category)
            guard grid.restrict(subject, in: category, to: allowed) else { continue }
            if firstOnly { return true }
            changed = true
        }
        return changed
    }

    /// Two items that could still go together cannot, when in some third
    /// category they have no candidate in common.
    static func noSharedPartner(_ grid: inout CandidateGrid, firstOnly: Bool) -> Bool {
        let categories = grid.shape.categoryCount
        var changed = false
        for category in 0..<categories {
            for item in 0..<grid.shape.itemCount {
                for other in (category + 1)..<categories {
                    var open = grid.mask(category, item, other)
                    while open != 0 {
                        let otherItem = open.trailingZeroBitCount
                        open &= open - 1
                        guard !haveSharedPartners(category, item, other, otherItem, in: grid) else { continue }
                        grid.remove(category, item, other, otherItem)
                        if firstOnly { return true }
                        changed = true
                    }
                }
            }
        }
        return changed
    }

    private static func haveSharedPartners(_ category: Int, _ item: Int, _ other: Int, _ otherItem: Int,
                                           in grid: CandidateGrid) -> Bool {
        for third in 0..<grid.shape.categoryCount where third != category && third != other {
            if grid.mask(category, item, third) & grid.mask(other, otherItem, third) == 0 { return false }
        }
        return true
    }

    /// In one block, two or three lines whose candidates together are just
    /// that many items take those items between them, so no other line can
    /// have them. Looked for in both directions of every block.
    static func lockedSets(_ grid: inout CandidateGrid, firstOnly: Bool) -> Bool {
        let categories = grid.shape.categoryCount
        var changed = false
        for category in 0..<categories {
            for other in 0..<categories where other != category {
                for size in [2, 3] where size <= grid.shape.itemCount - 2 {
                    guard lockedSets(ofSize: size, category, other, on: &grid, firstOnly: firstOnly) else { continue }
                    if firstOnly { return true }
                    changed = true
                }
            }
        }
        return changed
    }

    /// Line sets are tried in order of their lowest, then next, line.
    private static func lockedSets(ofSize size: Int, _ category: Int, _ other: Int,
                                   on grid: inout CandidateGrid, firstOnly: Bool) -> Bool {
        let items = grid.shape.itemCount
        var changed = false
        for first in 0..<items {
            for second in (first + 1)..<items {
                let pair = UInt8(1) << first | UInt8(1) << second
                // A set of two has no third line: the inner loop runs once.
                for third in size == 2 ? second..<(second + 1) : (second + 1)..<items {
                    let lines = pair | UInt8(1) << third
                    guard strip(lines, size, category, other, on: &grid) else { continue }
                    if firstOnly { return true }
                    changed = true
                }
            }
        }
        return changed
    }

    /// When the lines' candidates number exactly as many as the lines,
    /// removes those candidates from every other line of the block.
    private static func strip(_ lines: UInt8, _ size: Int, _ category: Int, _ other: Int,
                              on grid: inout CandidateGrid) -> Bool {
        let items = grid.shape.itemCount
        var taken: UInt8 = 0
        for line in 0..<items where lines & (UInt8(1) << line) != 0 {
            taken |= grid.mask(category, line, other)
        }
        guard taken.nonzeroBitCount == size else { return false }
        var changed = false
        for line in 0..<items where lines & (UInt8(1) << line) == 0 {
            if grid.keep(category, line, other, ~taken) { changed = true }
        }
        return changed
    }
}
