// One try at making a puzzle: pick a random answer, add true clues until
// the level's rules can finish it, then take clues away for as long as
// they still can.

import Foundation

/// What one try produced. It always has exactly one answer and can be
/// finished with the rules of the level that was aimed for.
struct ClueAttempt: Sendable {
    /// The clues, in the order they should be shown.
    let clues: [GridClue]
    /// For each clue, which of its equivalent wordings to use (0 or 1).
    let variants: [Int]
    let grade: PuzzleGrade
    /// How many times the rule solver was run to take clues away.
    let solverRuns: Int
}

/// Chooses the clues of one puzzle.
enum ClueSelection {
    /// Makes one puzzle aimed at `target`. Its level can come out lower,
    /// never higher. Everything random comes from `random`.
    static func attempt(shape: GridShape, target: PuzzleDifficulty, isLastOrdered: Bool = true,
                        using random: inout SeededRandom) -> ClueAttempt {
        let answer = CluePool.randomAnswer(shape: shape, using: &random)
        let candidates = CluePool.clues(for: answer, shape: shape, target: target,
                                        isLastOrdered: isLastOrdered, using: &random)
        var selection = Selection(shape: shape, target: target,
                                  clues: cluesThatHelp(candidates, shape: shape, target: target))
        selection.sortForRemoval()
        selection.raise()
        selection.removeUnneeded()
        var clues = selection.clues
        // Shuffled so the order shows neither a clue's kind nor when it was
        // added; graded afterwards, because the step counts follow the order.
        random.shuffle(&clues)
        let grade = PuzzleGrader.grade(shape: shape, clues: clues)
        let variants = clues.map { _ in random.below(2) }
        return ClueAttempt(clues: clues, variants: variants, grade: grade, solverRuns: selection.solverRuns)
    }

    /// Reads the candidates one at a time onto a blank grid, keeping each
    /// one that rules anything out, until the grid is solved.
    private static func cluesThatHelp(_ candidates: [GridClue], shape: GridShape,
                                      target: PuzzleDifficulty) -> [GridClue] {
        var grid = CandidateGrid(shape: shape)
        var kept: [GridClue] = []
        for clue in candidates {
            let removedBefore = grid.removedCount
            ClueRules.readFirst(clue, on: &grid)
            kept.append(clue)
            PuzzleGrader.sweep(&grid, clues: kept, upTo: target)
            // Nothing removed means the grid is unchanged: nothing to undo.
            if grid.removedCount == removedBefore { kept.removeLast() }
            if grid.isSolved { break }
        }
        return kept
    }
}

/// A clue list being cut down to what its level needs.
private struct Selection {
    let shape: GridShape
    let target: PuzzleDifficulty
    var clues: [GridClue]
    var solverRuns = 0

    /// Puts the clues in the order they are tried for removal: by kind
    /// (direct matches first, because a puzzle full of them is dull), then
    /// latest added first.
    mutating func sortForRemoval() {
        let keyed = clues.enumerated().map { (rank: Self.removalRank($0.element), index: $0.offset) }
        let order = keyed.sorted { ($0.rank, -$0.index) < ($1.rank, -$1.index) }
        clues = order.map { clues[$0.index] }
    }

    /// For medium and hard: if the puzzle could still be finished with the
    /// rules of the level below, takes away a clue that level needs, so
    /// the puzzle really is at the target level. Gives up after three
    /// rounds; the puzzle then grades lower.
    mutating func raise() {
        guard let lower = PuzzleDifficulty(rawValue: target.rawValue - 1),
              canSolve(clues, upTo: lower) else { return }
        for _ in 0..<3 {
            var firstRemovable: Int?
            for index in clues.indices {
                let rest = without(index)
                guard canSolve(rest, upTo: target) else { continue }
                if !canSolve(rest, upTo: lower) {
                    clues = rest
                    return
                }
                if firstRemovable == nil { firstRemovable = index }
            }
            guard let index = firstRemovable else { return }
            clues.remove(at: index)
        }
    }

    /// Drops every clue the target level's rules can do without. One pass
    /// is enough: a clue needed by a longer list is needed by a shorter one.
    mutating func removeUnneeded() {
        var index = 0
        while index < clues.count {
            let rest = without(index)
            if canSolve(rest, upTo: target) {
                clues = rest
            } else {
                index += 1
            }
        }
    }

    private func without(_ index: Int) -> [GridClue] {
        var rest = clues
        rest.remove(at: index)
        return rest
    }

    private mutating func canSolve(_ list: [GridClue], upTo level: PuzzleDifficulty) -> Bool {
        solverRuns += 1
        return PuzzleGrader.canSolve(shape: shape, clues: list, upTo: level)
    }

    private static func removalRank(_ clue: GridClue) -> Int {
        switch clue {
        case .same: return 0
        case .different: return 1
        case .allDifferent: return 2
        case .either: return 3
        case .before: return 4
        case .adjacent: return 5
        case .exactly: return 6
        }
    }
}
