// Compares the person's marks with the answer, when they ask. The answer
// is worked out from the made clues with the solver and never saved.

import Foundation

/// The one answer of a made puzzle, held in memory only.
struct AnswerKey: Hashable, Sendable {
    let solution: GridSolution

    init(solution: GridSolution) {
        self.solution = solution
    }

    /// Solves the clues; nil when they don't have exactly one answer. Can
    /// take a while on a large puzzle: call it off the main thread.
    init?(clues: [GridClue], definition: GridDefinition) {
        let shape = GridShape(categoryCount: definition.categories.count, itemCount: definition.itemCount)
        let outcome = GridSolver.solve(shape: shape, clues: clues)
        guard outcome.status == .unique, let solution = outcome.solutions.first else { return nil }
        self.solution = solution
    }

    func isMatch(_ square: CellAddress) -> Bool {
        solution.partner(of: square.a, in: square.b.category) == square.b.item
    }

    /// Whether a mark says something the answer doesn't. Blank is never wrong.
    func isWrong(_ mark: CellMark, at square: CellAddress) -> Bool {
        switch mark {
        case .blank: false
        case .no: isMatch(square)
        case .yes: !isMatch(square)
        }
    }
}

/// What a full grid gets wrong about one clue in the list.
struct ClueMisfit: Hashable, Sendable {
    var clueID: Clue.ID
    /// For example "Clue 10 doesn't fit: you have Hall with Ginger."
    var text: String
}

/// What a check found. Its sentences say no more than the person has asked
/// for: `headline` first, then `sectionLine`, then the squares.
struct CheckResult: Hashable, Sendable {
    enum Verdict: Sendable {
        case nothingMarked, allFit, someWrong
        /// A full grid, right or not.
        case solved, notSolved
    }

    let verdict: Verdict
    let headline: String
    /// A second line for a full grid.
    let detail: String?
    /// Which section the first wrong mark is in; nil when none is wrong.
    let sectionLine: String?
    /// The person's wrong marks, section by section.
    let wrong: [CellAddress]
    /// Every wrong match the grid shows, also ones help carried across.
    let wrongMatches: [CellAddress]
    /// On a full grid, a clue in the list that isn't true of it.
    let misfit: ClueMisfit?
    /// Said when the list has clues the app didn't make.
    let addedCluesNote: String?

    /// For example "Show the 6 Wrong Matches".
    var showWrongMatchesTitle: String {
        wrongMatches.count == 1 ? "Show the Wrong Match" : "Show the \(wrongMatches.count) Wrong Matches"
    }
}

/// Everything a check or a hint looks at, copied so it can run off the main thread.
struct CheckInput: Sendable {
    var definition: GridDefinition
    var marks: [CellAddress: CellMark]
    var evaluation: GridEvaluation
    var clues: [Clue]
    /// Empty when the puzzle can't be checked.
    var made: [MadeClue]

    /// The made clues that are still in the list with their numbers, in list order.
    var listed: [(number: Int, clue: MadeClue)] {
        clues.enumerated().compactMap { index, clue in
            made.first { $0.id == clue.id }.map { (index + 1, $0) }
        }
    }
}

/// Checks marks against the answer.
enum MarkCheck {
    static func result(for input: CheckInput, key: AnswerKey) -> CheckResult {
        let definition = input.definition
        let wrong = input.marks.filter { key.isWrong($0.value, at: $0.key) }.keys.sorted()
        let wrongMatches = input.evaluation.matches.filter { !key.isMatch($0) }
        let isFull = input.evaluation.isFilled
        let verdict: CheckResult.Verdict = isFull ? (wrongMatches.isEmpty ? .solved : .notSolved)
            : input.marks.isEmpty ? .nothingMarked : wrong.isEmpty ? .allFit : .someWrong
        let madeIDs = Set(input.made.map(\.id))
        let sectionLine = wrong.first.flatMap(definition.section(of:)).map {
            (wrong.count == 1 ? "It's in " : "One of them is in ") + definition.sectionName($0) + "."
        }
        return CheckResult(
            verdict: verdict,
            headline: headline(verdict, marks: input.marks.count, wrong: wrong.count),
            detail: detail(verdict, matches: definition.matchesNeeded, clues: input.made.count),
            sectionLine: sectionLine, wrong: wrong, wrongMatches: wrongMatches,
            misfit: verdict == .notSolved ? misfit(in: input) : nil,
            addedCluesNote: input.clues.allSatisfy { madeIDs.contains($0.id) } ? nil
                : "Clues you added aren't checked.")
    }

    private static func headline(_ verdict: CheckResult.Verdict, marks: Int, wrong: Int) -> String {
        switch verdict {
        case .nothingMarked: return "You haven't marked anything yet."
        case .allFit where marks == 1: return "Your 1 mark fits the clues."
        case .allFit: return "All \(marks) of your marks fit the clues."
        case .someWrong where marks == 1: return "Your 1 mark doesn't fit the clues."
        case .someWrong: return "\(wrong) of your \(marks) marks \(wrong == 1 ? "doesn't" : "don't") fit the clues."
        case .solved: return "Solved!"
        case .notSolved: return "Not quite yet"
        }
    }

    private static func detail(_ verdict: CheckResult.Verdict, matches: Int, clues: Int) -> String? {
        switch verdict {
        case .solved: "All \(matches) matches fit the \(clues) clues."
        case .notSolved: "Your marks are all still here."
        case .nothingMarked, .allFit, .someWrong: nil
        }
    }

    /// The first clue in the list that isn't true of a full grid. Nil when
    /// the grid's matches only disagree with each other.
    private static func misfit(in input: CheckInput) -> ClueMisfit? {
        for (number, made) in input.listed {
            guard let pairs = brokenPairs(made.clue, in: input), !pairs.isEmpty else { continue }
            let said = pairs.map { "\(input.definition.name(of: $0)) with \(input.definition.name(of: $1))" }
            return ClueMisfit(clueID: made.id,
                              text: "Clue \(number) doesn't fit: you have \(said.joined(separator: " and ")).")
        }
        return nil
    }

    /// The matches of a full grid that make the clue untrue; nil when it is true.
    private static func brokenPairs(_ clue: GridClue, in input: CheckInput) -> [(ItemRef, ItemRef)]? {
        let count = input.definition.itemCount
        func partner(_ ref: ItemRef, _ category: Int) -> ItemRef? {
            ref.category == category ? ref : input.evaluation.match(for: ref, inCategory: category, itemCount: count)
                .map { ItemRef(category: category, item: $0) }
        }
        func isMatched(_ a: ItemRef, _ b: ItemRef) -> Bool { a.category != b.category && partner(a, b.category) == b }
        func pairs(_ item: ItemRef, _ categories: [Int]) -> [(ItemRef, ItemRef)] {
            categories.compactMap { category in partner(item, category).map { (item, $0) } }
        }
        switch clue {
        case let .same(a, b):
            return isMatched(a, b) ? nil : pairs(a, [b.category])
        case let .different(a, b):
            return isMatched(a, b) ? [(a, b)] : nil
        case let .either(subject, b, c):
            if isMatched(subject, b) || isMatched(subject, c) { return nil }
            return pairs(subject, b.category == c.category ? [b.category] : [b.category, c.category])
        case let .allDifferent(list):
            for (index, a) in list.enumerated() {
                if let b = list[(index + 1)...].first(where: { isMatched(a, $0) }) { return [(a, b)] }
            }
            return nil
        case let .before(a, b, category), let .adjacent(a, b, category),
             let .exactly(a, b, _, category):
            if isMatched(a, b) { return [(a, b)] }
            guard let low = partner(a, category)?.item, let high = partner(b, category)?.item,
                  !isTrue(clue, gap: high - low) else { return nil }
            return [a, b].filter { $0.category != category }.flatMap { pairs($0, [category]) }
        }
    }

    /// Whether a comparison is true when its second item is `gap` places after its first.
    private static func isTrue(_ clue: GridClue, gap: Int) -> Bool {
        switch clue {
        case .before: gap >= 1
        case .adjacent: abs(gap) == 1
        case let .exactly(_, _, steps, _): gap == steps
        case .same, .different, .either, .allDifferent: true
        }
    }
}
