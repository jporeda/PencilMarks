// Shared fixtures for the grid tests: grids of any size, short cell addresses
// and a random number generator that repeats the same run every time.

import Foundation
@testable import PencilMarks

/// A repeatable random number generator (SplitMix64).
struct SeededGenerator: RandomNumberGenerator {
    var state: UInt64

    init(seed: UInt64) { state = seed }

    mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }
}

enum TestGrid {
    static func definition(categories: Int, items: Int) -> GridDefinition {
        GridDefinition(categories: (0..<categories).map { category in
            PuzzleCategory(name: "C\(category)", items: (0..<items).map { "c\(category)i\($0)" })
        })
    }

    static func cell(_ ca: Int, _ ia: Int, _ cb: Int, _ ib: Int) -> CellAddress {
        CellAddress(ItemRef(category: ca, item: ia), ItemRef(category: cb, item: ib))
    }

    /// Every square of every pairing of two categories.
    static func allCells(categories: Int, items: Int) -> [CellAddress] {
        var cells: [CellAddress] = []
        for first in 0..<categories {
            for second in (first + 1)..<max(categories, first + 1) {
                for row in 0..<items {
                    for column in 0..<items { cells.append(cell(first, row, second, column)) }
                }
            }
        }
        return cells
    }
}

/// All eight ways of setting the three help switches.
let everyHelpSetting: [HelpSettings] = (0..<8).map {
    HelpSettings(fillCrosses: $0 & 1 != 0, flagMistakes: $0 & 2 != 0, carryMatches: $0 & 4 != 0)
}
