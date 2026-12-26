// The grid rules of the easy level, the same ones the app's "fill in
// crosses" and "carry matches across" help use: a match crosses out its
// row and column, the last square left in a line is a match, and two
// matched items share everything else.

import Foundation

/// Rules that need no clue, only the grid.
enum GridRules {
    /// Applies the grid rules until nothing more changes, or the grid
    /// turns out to contradict itself.
    static func settle(_ grid: inout CandidateGrid) {
        let categories = grid.shape.categoryCount
        let items = grid.shape.itemCount
        var changed = true
        while changed && !grid.isContradictory {
            changed = false
            for category in 0..<categories {
                for item in 0..<items {
                    for other in 0..<categories where other != category {
                        if useMatch(category, item, other, on: &grid) { changed = true }
                    }
                }
            }
        }
    }

    /// When `item` has one candidate left in `other`, that is its match:
    /// nothing else goes with the match, and the pair share their candidates
    /// in every third category.
    private static func useMatch(_ category: Int, _ item: Int, _ other: Int,
                                 on grid: inout CandidateGrid) -> Bool {
        let only = grid.mask(category, item, other)
        guard only != 0, only & (only - 1) == 0 else { return false }
        let match = only.trailingZeroBitCount
        var changed = grid.keep(other, match, category, UInt8(1) << item)
        for third in 0..<grid.shape.categoryCount where third != category && third != other {
            let shared = grid.mask(category, item, third) & grid.mask(other, match, third)
            if grid.keep(category, item, third, shared) { changed = true }
            if grid.keep(other, match, third, shared) { changed = true }
        }
        return changed
    }
}
