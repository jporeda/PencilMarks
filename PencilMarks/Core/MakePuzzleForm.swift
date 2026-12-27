// The choices for making a random puzzle: how many categories, and how many
// items in each. Pure data, no storage or UI.

import Foundation

/// What a person has chosen to make. The seed decides everything else.
struct MakePuzzleForm: Equatable, Sendable {
    var categoryCount = 4
    var itemCount = 4

    /// A request the generator accepts. The level is drawn from the ones
    /// the size can have, and the generator draws the theme.
    func request(seed: UInt64) -> GeneratorRequest {
        var random = SeededRandom(seed: seed)
        let levels = PuzzleDifficulty.allCases.filter { PuzzleGenerator.canMake($0, itemCount: itemCount) }
        return GeneratorRequest(categoryCount: categoryCount, itemCount: itemCount,
                                difficulty: levels[random.below(levels.count)], seed: seed)
    }
}
