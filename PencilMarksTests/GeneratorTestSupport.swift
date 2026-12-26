// Shared helpers for the puzzle generator tests: a clue checker and a
// try-every-answer solver written apart from the app's own, so they can
// disagree with it.

import Foundation
@testable import PencilMarks

/// Short item reference: category, item.
func ref(_ category: Int, _ item: Int) -> ItemRef { ItemRef(category: category, item: item) }

/// The test's own idea of when a clue is true. `answer[c][e]` is the item of
/// category `c` that goes with item `e` of category 0.
enum TestChecker {
    static func holds(_ clue: GridClue, _ answer: [[Int]]) -> Bool {
        func row(_ r: ItemRef) -> Int { answer[r.category].firstIndex(of: r.item)! }
        func position(_ r: ItemRef, _ ordered: Int) -> Int { answer[ordered][row(r)] }
        switch clue {
        case let .same(a, b): return row(a) == row(b)
        case let .different(a, b): return row(a) != row(b)
        case let .either(subject, first, second): return row(subject) == row(first) || row(subject) == row(second)
        case let .allDifferent(list): return Set(list.map(row)).count == list.count
        case let .before(a, b, o): return position(a, o) < position(b, o)
        case let .exactly(a, b, steps, o): return position(b, o) - position(a, o) == steps
        case let .adjacent(a, b, o): return abs(position(a, o) - position(b, o)) == 1
        }
    }

    static func permutations(_ count: Int) -> [[Int]] {
        guard count > 0 else { return [[]] }
        return permutations(count - 1).flatMap { shorter in
            (0...shorter.count).map { place -> [Int] in
                var longer = shorter
                longer.insert(count - 1, at: place)
                return longer
            }
        }
    }

    /// Every possible answer: (items!)^(categories-1) of them.
    static func allAnswers(categories: Int, items: Int) -> [[[Int]]] {
        var answers: [[[Int]]] = [[Array(0..<items)]]
        let lines = permutations(items)
        for _ in 1..<categories {
            answers = answers.flatMap { answer in lines.map { answer + [$0] } }
        }
        return answers
    }

    static func answers(to clues: [GridClue], from all: [[[Int]]]) -> [[[Int]]] {
        all.filter { answer in clues.allSatisfy { holds($0, answer) } }
    }
}

/// Makes clues of every shape the solver accepts, true or not.
struct ClueDice {
    let categories: Int
    let items: Int
    var random: SeededGenerator

    init(categories: Int, items: Int, seed: UInt64) {
        self.categories = categories
        self.items = items
        random = SeededGenerator(seed: seed)
    }

    mutating func roll(_ bound: Int) -> Int { Int(random.next() % UInt64(bound)) }

    mutating func anyItem() -> ItemRef { ref(roll(categories), roll(items)) }

    mutating func answer() -> [[Int]] {
        [Array(0..<items)] + (1..<categories).map { _ in Array(0..<items).shuffled(using: &random) }
    }

    /// A valid clue of the given kind (0...6, in the order the enum lists them).
    mutating func clue(kind: Int) -> GridClue {
        let shape = GridShape(categoryCount: categories, itemCount: items)
        while true {
            let clue: GridClue
            switch kind {
            case 0: clue = .same(anyItem(), anyItem())
            case 1: clue = .different(anyItem(), anyItem())
            case 2: clue = .either(subject: anyItem(), anyItem(), anyItem())
            case 3: clue = .allDifferent([anyItem(), anyItem(), anyItem()])
            case 4: clue = .before(anyItem(), anyItem(), orderedBy: roll(categories))
            case 5: clue = .exactly(anyItem(), anyItem(), steps: 1 + roll(items - 1), orderedBy: roll(categories))
            default: clue = .adjacent(anyItem(), anyItem(), orderedBy: roll(categories))
            }
            if clue.isValid(in: shape) { return clue }
        }
    }

    /// A clue of the given kind that is true in `answer`.
    mutating func trueClue(kind: Int, _ answer: [[Int]]) -> GridClue {
        // Some kinds are rare or impossible to hit; fall back to "different".
        for _ in 0..<500 {
            let candidate = clue(kind: kind)
            if TestChecker.holds(candidate, answer) { return candidate }
        }
        return trueClue(kind: 1, answer)
    }
}

extension GridClue {
    /// Every item the clue names.
    var testRefs: [ItemRef] {
        switch self {
        case let .same(a, b), let .different(a, b): return [a, b]
        case let .either(subject, first, second): return [subject, first, second]
        case let .allDifferent(list): return list
        case let .before(a, b, _), let .adjacent(a, b, _): return [a, b]
        case let .exactly(a, b, _, _): return [a, b]
        }
    }
}

/// Every supported size.
let everyShape: [GridShape] = (3...6).flatMap { categories in
    (3...8).map { GridShape(categoryCount: categories, itemCount: $0) }
}

/// The sweep the generator tests share: more seeds where puzzles are cheap,
/// one at the large sizes, so a debug build stays quick enough.
let generatorSweep: [GeneratorRequest] = everyShape.flatMap { shape -> [GeneratorRequest] in
    let size = shape.categoryCount * shape.itemCount
    let seeds: ClosedRange<UInt64> = size <= 16 ? 1...8 : (size <= 25 ? 1...2 : 1...1)
    return PuzzleDifficulty.allCases.flatMap { level in
        seeds.map {
            GeneratorRequest(categoryCount: shape.categoryCount, itemCount: shape.itemCount,
                             difficulty: level, seed: $0)
        }
    }
}

/// Generates each request once, however many tests look at it.
actor SweepPuzzles {
    static let shared = SweepPuzzles()
    private var made: [GeneratorRequest: GeneratedPuzzle] = [:]

    func puzzle(_ request: GeneratorRequest) throws -> GeneratedPuzzle {
        if let puzzle = made[request] { return puzzle }
        let puzzle = try PuzzleGenerator.generate(request)
        made[request] = puzzle
        return puzzle
    }
}

extension GeneratorRequest {
    var shape: GridShape { GridShape(categoryCount: categoryCount, itemCount: itemCount) }
}
