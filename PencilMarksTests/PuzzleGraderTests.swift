// The grader over many made-up clue sets: it never claims to finish a puzzle
// that has no single answer, and its level does not depend on clue order.

import Foundation
import Testing
@testable import PencilMarks

struct PuzzleGraderTests {
    @Test(arguments: [(3, 3), (3, 4), (4, 3), (4, 4)])
    func staysSoundNestedAndOrderFree(size: (Int, Int)) {
        let shape = GridShape(categoryCount: size.0, itemCount: size.1)
        let all = TestChecker.allAnswers(categories: size.0, items: size.1)
        var dice = ClueDice(categories: size.0, items: size.1, seed: UInt64(size.0 * 10 + size.1))
        var graded: Set<PuzzleDifficulty?> = []
        for _ in 0..<60 {
            let answer = dice.answer()
            var clues = (0..<(3 + dice.roll(size.0 * size.1))).map { _ in
                dice.trueClue(kind: dice.roll(7), answer)
            }
            // A few matches, so that a good share of sets can be finished.
            clues += (0..<dice.roll((size.0 - 1) * size.1)).map { _ in dice.trueClue(kind: 0, answer) }
            let solvable = PuzzleDifficulty.allCases.map {
                PuzzleGrader.canSolve(shape: shape, clues: clues, upTo: $0)
            }
            #expect(!solvable[0] || solvable[1], "easy but not medium: \(clues)")
            #expect(!solvable[1] || solvable[2], "medium but not hard: \(clues)")
            if solvable.contains(true) {
                #expect(TestChecker.answers(to: clues, from: all).count == 1, "\(clues)")
            }
            let grade = PuzzleGrader.grade(shape: shape, clues: clues)
            let lowest = PuzzleDifficulty.allCases.first { solvable[$0.rawValue - 1] }
            #expect(grade.level == lowest, "\(clues)")
            #expect(PuzzleGrader.grade(shape: shape, clues: clues.reversed()).level == grade.level)
            var shuffled = clues
            shuffled.shuffle(using: &dice.random)
            #expect(PuzzleGrader.grade(shape: shape, clues: shuffled).level == grade.level)
            graded.insert(grade.level)
        }
        #expect(graded.contains(.easy) && graded.contains(nil), "the sets no longer cover both ends")
    }

    @Test(arguments: [
        [GridClue](),
        [.same(ref(0, 0), ref(1, 0)), .different(ref(0, 0), ref(1, 0))],
        [.same(ref(0, 0), ref(1, 0)), .same(ref(0, 1), ref(1, 0))],
        [.before(ref(0, 0), ref(0, 1), orderedBy: 2), .before(ref(0, 1), ref(0, 0), orderedBy: 2)],
        // An item of the ordered category has a fixed place: the last cannot come first.
        [.before(ref(2, 2), ref(0, 0), orderedBy: 2)]
    ])
    func hasNoLevelWhenItCannotBeFinished(clues: [GridClue]) {
        let shape = GridShape(categoryCount: 3, itemCount: 3)
        #expect(PuzzleGrader.grade(shape: shape, clues: clues).level == nil)
        for level in PuzzleDifficulty.allCases {
            #expect(!PuzzleGrader.canSolve(shape: shape, clues: clues, upTo: level))
        }
    }
}
