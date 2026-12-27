// The raw material for one try at making a puzzle: a random answer, and a
// long list of clues that are true of it, drawn at random. Every number
// here (weights, draw order) is part of what a seed means.

import Foundation

/// Draws answers and true clues.
enum CluePool {
    /// Out of 100, how often each kind is drawn for each level, in the
    /// order: same, different, either, allDifferent, before, exactly, adjacent.
    static func weights(for target: PuzzleDifficulty) -> [Int] {
        switch target {
        case .easy: return [16, 18, 22, 6, 14, 14, 10]
        case .medium: return [6, 14, 16, 8, 22, 18, 16]
        case .hard: return [2, 26, 30, 16, 12, 4, 10]
        }
    }

    /// The same for a puzzle with no ordered category, which can have no
    /// comparisons. Medium is not made: its rules re-read comparisons.
    static func weightsWithoutOrder(for target: PuzzleDifficulty) -> [Int] {
        target == .hard ? [2, 32, 44, 22, 0, 0, 0] : [22, 28, 38, 12, 0, 0, 0]
    }

    /// A random answer: every category after the first in a shuffled order.
    static func randomAnswer(shape: GridShape, using random: inout SeededRandom) -> GridSolution {
        var items = [Array(0..<shape.itemCount)]
        for _ in 1..<shape.categoryCount {
            items.append(random.shuffledIndices(shape.itemCount))
        }
        return GridSolution(items: items)
    }

    /// Clues true of `answer`, to be tried in this order: up to
    /// `4 * K * N + 20` different drawn clues, then every direct match the
    /// draw missed (shuffled), so the list always pins the answer down.
    /// Comparisons are drawn only when the last category is ordered.
    static func clues(for answer: GridSolution, shape: GridShape, target: PuzzleDifficulty,
                      isLastOrdered: Bool = true, using random: inout SeededRandom) -> [GridClue] {
        let wanted = 4 * shape.categoryCount * shape.itemCount + 20
        let weights = isLastOrdered ? weights(for: target) : weightsWithoutOrder(for: target)
        var pool: [GridClue] = []
        var seen: Set<GridClue> = []
        var draws = 0
        let draw = Draw(answer: answer, shape: shape)
        while pool.count < wanted && draws < 20 * wanted {
            draws += 1
            let kind = kindIndex(for: random.below(100), weights: weights)
            guard let clue = draw.clue(kind: kind, using: &random), seen.insert(clue).inserted else { continue }
            pool.append(clue)
        }
        var backstop = allMatches(of: answer, shape: shape).filter { !seen.contains($0) }
        random.shuffle(&backstop)
        return pool + backstop
    }

    /// Which kind a number under 100 picks, walking the weights in order.
    private static func kindIndex(for value: Int, weights: [Int]) -> Int {
        var remaining = value
        for (index, weight) in weights.enumerated() {
            if remaining < weight { return index }
            remaining -= weight
        }
        return weights.count - 1
    }

    /// Every `same` clue of the answer: category pairs in ascending order,
    /// then rows of the answer in ascending order.
    private static func allMatches(of answer: GridSolution, shape: GridShape) -> [GridClue] {
        var matches: [GridClue] = []
        for lower in 0..<shape.categoryCount {
            for higher in (lower + 1)..<shape.categoryCount {
                for row in 0..<shape.itemCount {
                    matches.append(.same(ItemRef(category: lower, item: answer.items[lower][row]),
                                         ItemRef(category: higher, item: answer.items[higher][row])))
                }
            }
        }
        return matches
    }
}

/// One draw of a true clue. A "row" is one line of the answer: the items,
/// one per category, that belong together.
private struct Draw {
    let answer: GridSolution
    let shape: GridShape

    /// A true clue of the kind at `kind` in the weights' order; nil when
    /// the draw cannot make one (an `adjacent` whose items are not one step apart).
    func clue(kind: Int, using random: inout SeededRandom) -> GridClue? {
        switch kind {
        case 0:
            let (first, second) = twoDifferent(below: shape.categoryCount, using: &random)
            let row = random.below(shape.itemCount)
            return .same(item(min(first, second), row), item(max(first, second), row))
        case 1:
            let (first, second) = twoDifferent(below: shape.categoryCount, using: &random)
            let (row, otherRow) = twoDifferent(below: shape.itemCount, using: &random)
            let a = item(first, row)
            let b = item(second, otherRow)
            return first < second ? .different(a, b) : .different(b, a)
        case 2:
            let (first, second) = twoDifferent(below: shape.categoryCount, using: &random)
            let (row, otherRow) = twoDifferent(below: shape.itemCount, using: &random)
            let options = [item(second, row), item(second, otherRow)].sorted { $0.item < $1.item }
            return .either(subject: item(first, row), options[0], options[1])
        case 3:
            let categories = random.shuffledIndices(shape.categoryCount).prefix(3)
            let rows = random.shuffledIndices(shape.itemCount).prefix(3)
            let items = zip(categories, rows).map { item($0, $1) }
            return .allDifferent(items.sorted { $0.category < $1.category })
        default:
            return comparison(kind: kind, using: &random)
        }
    }

    /// `before` (kind 4), `exactly` (5) or `adjacent` (6) between two rows,
    /// each named by an item outside the ordered (last) category.
    private func comparison(kind: Int, using random: inout SeededRandom) -> GridClue? {
        let ordered = shape.categoryCount - 1
        let firstCategory = random.below(ordered)
        let secondCategory = random.below(ordered)
        var (low, high) = twoDifferent(below: shape.itemCount, using: &random)
        if answer.items[ordered][low] > answer.items[ordered][high] { swap(&low, &high) }
        let steps = answer.items[ordered][high] - answer.items[ordered][low]
        let a = item(firstCategory, low)
        let b = item(secondCategory, high)
        switch kind {
        case 4:
            return .before(a, b, orderedBy: ordered)
        case 5:
            return .exactly(a, b, steps: steps, orderedBy: ordered)
        default:
            guard steps == 1 else { return nil }
            let inOrder = (a.category, a.item) <= (b.category, b.item)
            return inOrder ? .adjacent(a, b, orderedBy: ordered) : .adjacent(b, a, orderedBy: ordered)
        }
    }

    /// Two different numbers under `bound`: the first uniform, the second
    /// uniform among the rest.
    private func twoDifferent(below bound: Int, using random: inout SeededRandom) -> (Int, Int) {
        let first = random.below(bound)
        var second = random.below(bound - 1)
        if second >= first { second += 1 }
        return (first, second)
    }

    /// The item of `category` in a row of the answer.
    private func item(_ category: Int, _ row: Int) -> ItemRef {
        ItemRef(category: category, item: answer.items[category][row])
    }
}
