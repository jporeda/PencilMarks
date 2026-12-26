// One small puzzle per reasoning rule. Each was searched for with a separate
// implementation of the rules so that it cannot be finished without the rule
// it is named for.

import Foundation
import Testing
@testable import PencilMarks

private struct RuleCase: Sendable, CustomTestStringConvertible {
    let rule: String
    let categories: Int
    let items: Int
    /// The lowest level whose rules finish the puzzle.
    let level: PuzzleDifficulty
    let clues: [GridClue]

    var testDescription: String { rule }
    var shape: GridShape { GridShape(categoryCount: categories, itemCount: items) }
}

private let ruleCases: [RuleCase] = [
    RuleCase(rule: "match, only one left, carry", categories: 3, items: 3, level: .easy, clues: [
        .same(ref(1, 1), ref(2, 0)), .same(ref(0, 0), ref(1, 2)), .same(ref(0, 1), ref(2, 1))]),
    RuleCase(rule: "not a match", categories: 3, items: 3, level: .easy, clues: [
        .different(ref(1, 1), ref(2, 1)), .different(ref(0, 1), ref(1, 2)),
        .same(ref(0, 2), ref(1, 1)), .same(ref(1, 0), ref(2, 0))]),
    RuleCase(rule: "either, read once", categories: 3, items: 3, level: .easy, clues: [
        .same(ref(0, 2), ref(2, 2)), .same(ref(0, 0), ref(1, 0)), .different(ref(0, 0), ref(2, 1)),
        .either(subject: ref(1, 1), ref(0, 0), ref(0, 2))]),
    RuleCase(rule: "all different", categories: 3, items: 3, level: .easy, clues: [
        .same(ref(0, 0), ref(1, 0)), .different(ref(0, 2), ref(2, 1)),
        .allDifferent([ref(0, 2), ref(1, 2), ref(2, 0)])]),
    RuleCase(rule: "before, read once", categories: 3, items: 3, level: .easy, clues: [
        .before(ref(0, 1), ref(1, 0), orderedBy: 2), .same(ref(0, 2), ref(2, 0)),
        .different(ref(1, 1), ref(2, 0))]),
    RuleCase(rule: "exact gap, read once", categories: 3, items: 3, level: .easy, clues: [
        .same(ref(0, 2), ref(1, 1)), .exactly(ref(1, 0), ref(0, 0), steps: 2, orderedBy: 2)]),
    RuleCase(rule: "before, read again", categories: 3, items: 4, level: .medium, clues: [
        .same(ref(1, 2), ref(2, 2)), .before(ref(0, 3), ref(1, 3), orderedBy: 2),
        .same(ref(0, 2), ref(1, 1)), .same(ref(0, 0), ref(2, 0))]),
    RuleCase(rule: "exact gap, read again", categories: 3, items: 4, level: .medium, clues: [
        .exactly(ref(1, 3), ref(0, 2), steps: 2, orderedBy: 2),
        .exactly(ref(0, 1), ref(0, 0), steps: 2, orderedBy: 2),
        .exactly(ref(1, 1), ref(1, 2), steps: 3, orderedBy: 2)]),
    RuleCase(rule: "next to, read again", categories: 3, items: 4, level: .medium, clues: [
        .same(ref(0, 0), ref(2, 0)), .adjacent(ref(0, 0), ref(0, 3), orderedBy: 2),
        .different(ref(1, 0), ref(2, 1)), .same(ref(0, 2), ref(1, 3)), .same(ref(1, 1), ref(2, 3))]),
    RuleCase(rule: "either across two categories", categories: 3, items: 3, level: .medium, clues: [
        .same(ref(0, 1), ref(2, 1)), .either(subject: ref(1, 1), ref(0, 2), ref(2, 0)),
        .same(ref(1, 0), ref(2, 0))]),
    RuleCase(rule: "either through a third category", categories: 4, items: 4, level: .hard, clues: [
        .different(ref(1, 0), ref(2, 3)), .different(ref(0, 3), ref(1, 1)),
        .either(subject: ref(0, 2), ref(2, 1), ref(1, 0)), .either(subject: ref(0, 3), ref(1, 0), ref(1, 1)),
        .either(subject: ref(3, 0), ref(0, 0), ref(2, 0)), .either(subject: ref(1, 2), ref(3, 2), ref(0, 3)),
        .either(subject: ref(2, 0), ref(3, 1), ref(1, 0)), .either(subject: ref(2, 0), ref(1, 1), ref(0, 0))]),
    RuleCase(rule: "no shared partner", categories: 4, items: 4, level: .hard, clues: [
        .either(subject: ref(3, 2), ref(1, 0), ref(1, 2)),
        .allDifferent([ref(0, 3), ref(1, 3), ref(2, 0)]), .allDifferent([ref(0, 0), ref(2, 2), ref(3, 1)]),
        .allDifferent([ref(0, 2), ref(2, 1), ref(3, 1)]), .allDifferent([ref(0, 2), ref(2, 2), ref(3, 0)]),
        .allDifferent([ref(0, 3), ref(1, 2), ref(3, 2)]), .allDifferent([ref(0, 1), ref(1, 1), ref(2, 3)])]),
    RuleCase(rule: "locked set", categories: 3, items: 4, level: .hard, clues: [
        .allDifferent([ref(0, 0), ref(1, 2), ref(2, 2)]), .allDifferent([ref(0, 0), ref(1, 0), ref(2, 2)]),
        .either(subject: ref(2, 0), ref(1, 1), ref(1, 3)),
        .allDifferent([ref(0, 1), ref(1, 2), ref(2, 2)]), .allDifferent([ref(0, 1), ref(1, 1), ref(2, 1)]),
        .allDifferent([ref(0, 2), ref(1, 1), ref(2, 1)])])
]

struct GraderRuleTests {
    @Test(arguments: ruleCases)
    private func needsExactlyItsLevel(testCase: RuleCase) {
        for level in PuzzleDifficulty.allCases {
            #expect(PuzzleGrader.canSolve(shape: testCase.shape, clues: testCase.clues, upTo: level)
                    == (level >= testCase.level), "\(level)")
        }
    }

    @Test(arguments: ruleCases)
    private func gradesAtItsLevelWithTheStepsToMatch(testCase: RuleCase) {
        let grade = PuzzleGrader.grade(shape: testCase.shape, clues: testCase.clues)
        #expect(grade.level == testCase.level)
        switch testCase.level {
        case .easy:
            #expect(grade.rereadSteps == 0 && grade.combineSteps == 0)
        case .medium:
            #expect(grade.rereadSteps > 0 && grade.combineSteps == 0)
        case .hard:
            #expect(grade.combineSteps > 0)
        }
    }

    /// The hand cases themselves must be fair puzzles.
    @Test(arguments: ruleCases)
    private func hasOneAnswer(testCase: RuleCase) {
        let all = TestChecker.allAnswers(categories: testCase.categories, items: testCase.items)
        #expect(TestChecker.answers(to: testCase.clues, from: all).count == 1)
        #expect(GridSolver.solve(shape: testCase.shape, clues: testCase.clues).status == .unique)
    }
}
