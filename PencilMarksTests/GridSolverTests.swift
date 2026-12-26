// The counting solver: none, one or several answers, checked against trying
// every answer, for every kind of clue.

import Foundation
import Testing
@testable import PencilMarks

private let small = GridShape(categoryCount: 3, itemCount: 3)

private func solve(_ clues: [GridClue], _ shape: GridShape = small) -> SolveOutcome {
    GridSolver.solve(shape: shape, clues: clues)
}

struct GridSolverTests {
    @Test func noCluesGivesSeveralAnswersAndStopsAtTwo() {
        let outcome = solve([])
        #expect(outcome.status == .multiple)
        #expect(outcome.solutions.count == 2)
        #expect(Set(outcome.solutions).count == 2)
        #expect(outcome.nodes > 1)
    }

    @Test func enoughMatchesGiveTheOneAnswer() {
        let outcome = solve([.same(ref(0, 0), ref(1, 1)), .same(ref(0, 1), ref(1, 2)),
                             .same(ref(0, 0), ref(2, 2)), .same(ref(0, 1), ref(2, 0))])
        #expect(outcome.status == .unique)
        #expect(outcome.solutions.map(\.items) == [[[0, 1, 2], [1, 2, 0], [2, 0, 1]]])
    }

    @Test func oneMatchShortOfAnAnswerGivesTwo() {
        let outcome = solve([.same(ref(0, 0), ref(1, 1)), .same(ref(0, 1), ref(1, 2)),
                             .same(ref(0, 0), ref(2, 2))])
        #expect(outcome.status == .multiple)
        #expect(outcome.solutions.count == 2)
    }

    @Test(arguments: [
        [GridClue.same(ref(0, 0), ref(1, 0)), .different(ref(0, 0), ref(1, 0))],
        [.same(ref(0, 0), ref(1, 0)), .same(ref(0, 1), ref(1, 0))],
        // A circle of "before".
        [.before(ref(0, 0), ref(0, 1), orderedBy: 2), .before(ref(0, 1), ref(0, 2), orderedBy: 2),
         .before(ref(0, 2), ref(0, 0), orderedBy: 2)],
        // A chain one longer than the places there are.
        [.before(ref(0, 0), ref(0, 1), orderedBy: 2), .before(ref(0, 1), ref(0, 2), orderedBy: 2),
         .before(ref(0, 2), ref(1, 0), orderedBy: 2), .different(ref(0, 0), ref(1, 0)),
         .different(ref(0, 1), ref(1, 0)), .different(ref(0, 2), ref(1, 0))]
    ])
    func contradictoryCluesHaveNoAnswer(clues: [GridClue]) {
        let outcome = solve(clues)
        #expect(outcome.status == .none)
        #expect(outcome.solutions.isEmpty)
    }

    /// Matches alone fill the grid, with every item's place equal to its
    /// number. A clue that is false there must still be noticed, although
    /// nothing is left open to re-read it against.
    @Test(arguments: [
        GridClue.adjacent(ref(0, 0), ref(0, 2), orderedBy: 2),
        .before(ref(0, 2), ref(0, 1), orderedBy: 2),
        .exactly(ref(0, 0), ref(0, 2), steps: 1, orderedBy: 2),
        .either(subject: ref(1, 0), ref(0, 1), ref(2, 2))
    ])
    func aFullGridThatBreaksAClueIsNotAnAnswer(broken: GridClue) {
        let shape = GridShape(categoryCount: 3, itemCount: 4)
        let matches = (0..<4).flatMap { item -> [GridClue] in
            [.same(ref(0, item), ref(1, item)), .same(ref(0, item), ref(2, item))]
        }
        #expect(solve(matches, shape).status == .unique)
        let outcome = solve(matches + [broken], shape)
        #expect(outcome.status == .none)
        #expect(outcome.solutions.isEmpty)
        #expect(PuzzleGrader.grade(shape: shape, clues: matches + [broken]).level == nil)
        for level in PuzzleDifficulty.allCases {
            #expect(!PuzzleGrader.canSolve(shape: shape, clues: matches + [broken], upTo: level), "\(level)")
        }
    }

    /// A made puzzle that once crashed the generator: one answer, but a
    /// search branch filled the grid against the "next to" clue and counted it.
    @Test func aBranchThatBreaksANextToClueIsNotCounted() {
        let shape = GridShape(categoryCount: 3, itemCount: 4)
        let clues: [GridClue] = [
            .different(ref(0, 3), ref(2, 0)), .allDifferent([ref(0, 0), ref(1, 1), ref(2, 2)]),
            .different(ref(0, 1), ref(1, 3)), .same(ref(1, 2), ref(2, 3)),
            .either(subject: ref(2, 1), ref(0, 0), ref(0, 1)), .adjacent(ref(0, 1), ref(0, 3), orderedBy: 2),
            .either(subject: ref(1, 3), ref(0, 1), ref(0, 2))
        ]
        let outcome = solve(clues, shape)
        #expect(outcome.status == .unique)
        #expect(outcome.solutions.map(\.items) == [[[0, 1, 2, 3], [2, 1, 3, 0], [3, 1, 0, 2]]])
    }

    @Test func theLongestExactGapPinsBothEnds() throws {
        let shape = GridShape(categoryCount: 3, itemCount: 8)
        let outcome = solve([.exactly(ref(0, 0), ref(0, 1), steps: 7, orderedBy: 2)], shape)
        let answer = try #require(outcome.solutions.first)
        #expect(answer.items[2][0] == 0)
        #expect(answer.items[2][1] == 7)
    }

    @Test func repeatedCluesChangeNothing() {
        let clue = GridClue.same(ref(0, 0), ref(1, 1))
        #expect(solve([clue, clue, clue]).status == .multiple)
    }

    @Test func aNodeLimitGivesUpInsteadOfGuessing() {
        #expect(GridSolver.solve(shape: small, clues: [], nodeLimit: 1).status == .gaveUp)
    }

    @Test(arguments: [
        GridClue.same(ref(0, 0), ref(3, 0)),
        .same(ref(0, 3), ref(1, 0)),
        .same(ref(0, -1), ref(1, 0)),
        .same(ref(1, 0), ref(1, 1)),
        .different(ref(1, 0), ref(1, 1)),
        .either(subject: ref(0, 0), ref(0, 1), ref(1, 0)),
        .either(subject: ref(0, 0), ref(1, 1), ref(1, 1)),
        .allDifferent([ref(0, 0)]),
        .allDifferent([ref(0, 0), ref(1, 0), ref(0, 0)]),
        .before(ref(0, 0), ref(1, 0), orderedBy: 3),
        .before(ref(0, 0), ref(0, 0), orderedBy: 2),
        .adjacent(ref(2, 0), ref(2, 1), orderedBy: 2),
        .exactly(ref(0, 0), ref(1, 0), steps: 0, orderedBy: 2),
        .exactly(ref(0, 0), ref(1, 0), steps: 3, orderedBy: 2)
    ])
    func badCluesAreRefused(clue: GridClue) {
        #expect(!clue.isValid(in: small))
        #expect(solve([clue]).status == .invalid)
        #expect(PuzzleGrader.grade(shape: small, clues: [clue]).level == nil)
    }

    @Test(arguments: [(2, 4), (7, 4), (3, 2), (3, 9)])
    func unsupportedSizesAreRefused(categories: Int, items: Int) {
        let shape = GridShape(categoryCount: categories, itemCount: items)
        #expect(!shape.isSupported)
        #expect(solve([], shape).status == .invalid)
    }

    /// Kinds 0...6 one at a time (with a few matches so some sets have one
    /// answer), then all mixed. Random clues are often contradictory.
    @Test(arguments: 0...7, [(3, 3), (3, 4), (4, 3)])
    func agreesWithTryingEveryAnswer(kind: Int, size: (Int, Int)) {
        let shape = GridShape(categoryCount: size.0, itemCount: size.1)
        let all = TestChecker.allAnswers(categories: size.0, items: size.1)
        var dice = ClueDice(categories: size.0, items: size.1, seed: UInt64(kind * 100 + size.0 * 10 + size.1))
        var seen: Set<Int> = []
        for round in 0..<60 {
            let answer = dice.answer()
            let honest = round % 2 == 0
            var clues = (0..<(1 + dice.roll(7))).map { _ -> GridClue in
                let k = kind == 7 ? dice.roll(7) : kind
                return honest ? dice.trueClue(kind: k, answer) : dice.clue(kind: k)
            }
            // From no extra matches to plenty, so single answers turn up too.
            clues += (0..<dice.roll(2 * (size.0 - 1) * size.1)).map { _ in dice.trueClue(kind: 0, answer) }
            let expected = TestChecker.answers(to: clues, from: all)
            let outcome = GridSolver.solve(shape: shape, clues: clues)
            let status: SolveStatus = expected.isEmpty ? .none : (expected.count == 1 ? .unique : .multiple)
            seen.insert(min(expected.count, 2))
            #expect(outcome.status == status, "\(clues)")
            #expect(outcome.solutions.count == min(expected.count, 2), "\(clues)")
            #expect(outcome.solutions.allSatisfy { expected.contains($0.items) }, "\(clues)")
            #expect(Set(outcome.solutions).count == outcome.solutions.count)
        }
        #expect(seen.count == 3, "the random sets no longer cover none, one and several")
    }

    @Test func holdsAgreesWithTheTestsOwnChecker() {
        let all = TestChecker.allAnswers(categories: 3, items: 4)
        var dice = ClueDice(categories: 3, items: 4, seed: 11)
        for _ in 0..<200 {
            let clue = dice.clue(kind: dice.roll(7))
            let answer = all[dice.roll(all.count)]
            #expect(GridSolution(items: answer).holds(clue) == TestChecker.holds(clue, answer), "\(clue) \(answer)")
        }
    }

    @Test func partnerFollowsTheAnswerBothWays() {
        let answer = GridSolution(items: [[0, 1, 2], [1, 2, 0], [2, 0, 1]])
        #expect(answer.partner(of: ref(0, 0), in: 1) == 1)
        #expect(answer.partner(of: ref(1, 1), in: 0) == 0)
        #expect(answer.partner(of: ref(1, 1), in: 2) == 2)
        #expect(answer.partner(of: ref(2, 1), in: 2) == 1)
    }
}
