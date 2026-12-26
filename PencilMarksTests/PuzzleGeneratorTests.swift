// What every generated puzzle must be, at every size and level: one answer,
// no clue to spare, the level it says, and a draft that can be saved.

import Foundation
import Testing
@testable import PencilMarks

struct PuzzleGeneratorTests {
    @Test(arguments: generatorSweep)
    func hasExactlyOneAnswer(request: GeneratorRequest) async throws {
        let puzzle = try await SweepPuzzles.shared.puzzle(request)
        let outcome = GridSolver.solve(shape: request.shape, clues: puzzle.clues)
        #expect(outcome.status == .unique)
        let answer = try #require(outcome.solutions.first)
        #expect(puzzle.clues.allSatisfy { TestChecker.holds($0, answer.items) })
    }

    /// The same, but without trusting the app's solver: every answer is tried.
    @Test(arguments: generatorSweep.filter {
        ($0.categoryCount == 3 && $0.itemCount <= 5) || ($0.categoryCount == 4 && $0.itemCount <= 4)
    })
    func hasExactlyOneAnswerWhenEveryAnswerIsTried(request: GeneratorRequest) async throws {
        let puzzle = try await SweepPuzzles.shared.puzzle(request)
        let all = TestChecker.allAnswers(categories: request.categoryCount, items: request.itemCount)
        #expect(TestChecker.answers(to: puzzle.clues, from: all).count == 1)
    }

    /// "Needed" is against the rules of the level asked for (design, section 6).
    @Test(arguments: generatorSweep)
    func noClueCanBeDropped(request: GeneratorRequest) async throws {
        let puzzle = try await SweepPuzzles.shared.puzzle(request)
        let level = request.difficulty
        try #require(PuzzleGrader.canSolve(shape: request.shape, clues: puzzle.clues, upTo: level))
        for index in puzzle.clues.indices {
            var fewer = puzzle.clues
            let dropped = fewer.remove(at: index)
            #expect(!PuzzleGrader.canSolve(shape: request.shape, clues: fewer, upTo: level),
                    "\(dropped) is not needed")
        }
    }

    @Test(arguments: generatorSweep)
    func reportsTheLevelItReallyIs(request: GeneratorRequest) async throws {
        let puzzle = try await SweepPuzzles.shared.puzzle(request)
        let grade = PuzzleGrader.grade(shape: request.shape, clues: puzzle.clues)
        #expect(puzzle.grade == grade)
        let level = try #require(grade.level)
        #expect(puzzle.matchesRequest == (level == request.difficulty))
        #expect(level <= request.difficulty)
        #expect(puzzle.attempts >= 1)
        #expect(puzzle.attempts <= PuzzleGenerator.attemptLimit(for: request.shape))
        if request.difficulty == .easy {
            #expect(puzzle.matchesRequest)
            #expect(puzzle.attempts == 1)
        }
        if request.difficulty == .medium && request.itemCount >= 4 {
            #expect(puzzle.matchesRequest)
        }
    }

    @Test(arguments: generatorSweep)
    func cluesAreOfTheShapesTheGeneratorMayMake(request: GeneratorRequest) async throws {
        let puzzle = try await SweepPuzzles.shared.puzzle(request)
        let ordered = request.categoryCount - 1
        #expect(Set(puzzle.clues).count == puzzle.clues.count, "a clue is there twice")
        for clue in puzzle.clues {
            #expect(clue.isValid(in: request.shape), "\(clue)")
            switch clue {
            case let .either(_, first, second):
                #expect(first.category == second.category && first.item < second.item, "\(clue)")
            case let .allDifferent(list):
                #expect(list.count == 3 && Set(list.map(\.category)).count == 3, "\(clue)")
            case let .before(a, b, o), let .adjacent(a, b, o), let .exactly(a, b, _, o):
                #expect(o == ordered && a.category != ordered && b.category != ordered, "\(clue)")
            case .same, .different:
                break
            }
        }
    }

    @Test(arguments: generatorSweep)
    func draftCanBeSavedAndFitsTheRequest(request: GeneratorRequest) async throws {
        let puzzle = try await SweepPuzzles.shared.puzzle(request)
        let draft = puzzle.draft
        #expect(draft.problems.isEmpty)
        #expect(draft.categories.count == request.categoryCount)
        #expect(draft.categories.allSatisfy { $0.items.count == request.itemCount })
        #expect(draft.clueTexts.count == puzzle.clues.count)
        #expect(Set(draft.clueTexts).count == draft.clueTexts.count, "two clues read the same")

        let names = draft.categories.flatMap(\.items)
        let everyName = [draft.title] + draft.categories.map(\.name) + names
        #expect(everyName.allSatisfy { (1...20).contains($0.count) && $0 == $0.trimmed }, "\(everyName)")
        #expect(Set(names.map { $0.lowercased() }).count == names.count, "\(names)")
    }

    /// Hard at 3 items per category is the one level that cannot be made.
    @Test(arguments: [3, 4, 5, 6], [1, 2, 3] as [UInt64])
    func hardWithThreeItemsFallsBackToAFlaggedPuzzle(categories: Int, seed: UInt64) throws {
        let request = GeneratorRequest(categoryCount: categories, itemCount: 3, difficulty: .hard, seed: seed)
        let puzzle = try PuzzleGenerator.generate(request)
        #expect(!puzzle.matchesRequest)
        let level = try #require(puzzle.grade.level)
        #expect(level != .hard)
        // Medium comes up often at these two sizes, so the closest puzzle is medium.
        if categories == 3 || categories == 6 { #expect(level == .medium) }
        #expect(puzzle.draft.problems.isEmpty)
        #expect(GridSolver.solve(shape: request.shape, clues: puzzle.clues).status == .unique)
        #expect(puzzle.attempts <= PuzzleGenerator.attemptLimit(for: request.shape))
    }

    @Test func canMakeSaysNoOnlyForHardWithThreeItems() {
        for level in PuzzleDifficulty.allCases {
            for items in 3...8 {
                #expect(PuzzleGenerator.canMake(level, itemCount: items) == !(level == .hard && items == 3))
            }
        }
    }

    /// Guards against a generator that always settles for something easier.
    @Test(arguments: [(3, 4), (4, 5), (5, 5)])
    func hardIsReallyMade(size: (Int, Int)) throws {
        let puzzles = try (1...3).map { seed in
            try PuzzleGenerator.generate(GeneratorRequest(categoryCount: size.0, itemCount: size.1,
                                                          difficulty: .hard, seed: UInt64(seed)))
        }
        #expect(puzzles.contains { $0.matchesRequest && $0.grade.level == .hard && $0.grade.combineSteps > 0 })
    }

    @Test(arguments: [(3, 3, 106), (3, 4, 80), (4, 4, 60), (6, 8, 20), (5, 8, 24)])
    func attemptLimitShrinksWithSize(categories: Int, items: Int, limit: Int) {
        let shape = GridShape(categoryCount: categories, itemCount: items)
        #expect(PuzzleGenerator.attemptLimit(for: shape) == limit)
    }

    @Test(arguments: [(2, 4), (7, 4), (4, 2), (4, 9), (0, 0), (-1, 4), (4, -1)])
    func refusesSizesOutOfRange(categories: Int, items: Int) {
        let request = GeneratorRequest(categoryCount: categories, itemCount: items, difficulty: .easy, seed: 1)
        #expect(throws: GeneratorError.sizeOutOfRange) { try PuzzleGenerator.generate(request) }
    }

    @Test(arguments: ["no-such-theme", ""])
    func refusesAnUnknownTheme(id: String) {
        let request = GeneratorRequest(categoryCount: 3, itemCount: 3, difficulty: .easy, seed: 1, themeID: id)
        #expect(throws: GeneratorError.unknownTheme) { try PuzzleGenerator.generate(request) }
    }
}
