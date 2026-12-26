// What one clue says about the solver's grid: what it rules out when first
// read, and what it rules out when read again after the grid has filled in.
// The clue must be valid for the grid (`GridClue.isValid`).

import Foundation

/// The reasoning rules that use one clue by itself.
enum ClueRules {
    /// Marks what the clue says with nothing else known (the easy level).
    static func readFirst(_ clue: GridClue, on grid: inout CandidateGrid) {
        let count = grid.shape.itemCount
        let full = grid.full
        switch clue {
        case let .same(a, b):
            grid.restrict(a, in: b.category, to: bit(b))
        case let .different(a, b):
            grid.exclude(a, b)
        case let .either(subject, b, c):
            // Options in two categories say nothing until one is ruled out.
            guard b.category == c.category else { return }
            grid.restrict(subject, in: b.category, to: bit(b) | bit(c))
        case let .allDifferent(list):
            for (index, a) in list.enumerated() {
                for b in list[(index + 1)...] { grid.exclude(a, b) }
            }
        case let .before(a, b, category):
            grid.exclude(a, b)
            grid.restrictPositions(of: a, orderedBy: category, to: full >> 1)
            grid.restrictPositions(of: b, orderedBy: category, to: full & ~1)
        case let .exactly(a, b, steps, category):
            grid.exclude(a, b)
            grid.restrictPositions(of: a, orderedBy: category, to: low(count - steps))
            grid.restrictPositions(of: b, orderedBy: category, to: full & ~low(steps))
        case let .adjacent(a, b, _):
            grid.exclude(a, b)
        }
    }

    /// Reads a clue again against the grid as it now stands (the medium
    /// level). Only comparison clues, and `either` clues whose options are
    /// in two categories, can say more. Returns whether anything changed.
    @discardableResult
    static func reread(_ clue: GridClue, on grid: inout CandidateGrid) -> Bool {
        guard !grid.isContradictory else { return false }
        switch clue {
        case .same, .different, .allDifferent:
            return false
        case let .either(subject, b, c):
            guard b.category != c.category else { return false }
            return rereadEither(subject, b, c, on: &grid)
        case let .before(a, b, category):
            return rereadBefore(a, b, orderedBy: category, on: &grid)
        case let .exactly(a, b, steps, category):
            let full = grid.full
            let first = grid.positions(of: b, orderedBy: category) >> steps
            var changed = grid.restrictPositions(of: a, orderedBy: category, to: first)
            let second = (grid.positions(of: a, orderedBy: category) << steps) & full
            if grid.restrictPositions(of: b, orderedBy: category, to: second) { changed = true }
            return changed
        case let .adjacent(a, b, category):
            var changed = grid.restrictPositions(
                of: a, orderedBy: category, to: beside(grid.positions(of: b, orderedBy: category), grid.full))
            if grid.restrictPositions(
                of: b, orderedBy: category, to: beside(grid.positions(of: a, orderedBy: category), grid.full)) {
                changed = true
            }
            return changed
        }
    }

    /// `first` sits below the highest place `second` can take, and
    /// `second` above the lowest place `first` can take.
    private static func rereadBefore(_ first: ItemRef, _ second: ItemRef, orderedBy category: Int,
                                     on grid: inout CandidateGrid) -> Bool {
        let secondPlaces = grid.positions(of: second, orderedBy: category)
        guard secondPlaces != 0 else { return false }
        let highest = 7 - secondPlaces.leadingZeroBitCount
        var changed = grid.restrictPositions(of: first, orderedBy: category, to: low(highest))
        let firstPlaces = grid.positions(of: first, orderedBy: category)
        guard firstPlaces != 0 else { return changed }
        let above = grid.full & ~low(firstPlaces.trailingZeroBitCount + 1)
        if grid.restrictPositions(of: second, orderedBy: category, to: above) { changed = true }
        return changed
    }

    /// When one option is ruled out, the subject goes with the other.
    private static func rereadEither(_ subject: ItemRef, _ b: ItemRef, _ c: ItemRef,
                                     on grid: inout CandidateGrid) -> Bool {
        var changed = false
        if grid.candidates(of: subject, in: b.category) & bit(b) == 0 {
            changed = grid.restrict(subject, in: c.category, to: bit(c))
        }
        if grid.candidates(of: subject, in: c.category) & bit(c) == 0,
           grid.restrict(subject, in: b.category, to: bit(b)) {
            changed = true
        }
        return changed
    }

    private static func bit(_ ref: ItemRef) -> UInt8 {
        UInt8(1) << ref.item
    }

    /// The lowest `count` bits.
    private static func low(_ count: Int) -> UInt8 {
        UInt8(truncatingIfNeeded: (1 << count) - 1)
    }

    /// The places one step above or below any place in `places`.
    private static func beside(_ places: UInt8, _ full: UInt8) -> UInt8 {
        ((places << 1) | (places >> 1)) & full
    }
}
