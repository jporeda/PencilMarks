// The same request makes the same puzzle, different seeds make different
// ones, and the largest size does not take forever.

import Foundation
import Testing
@testable import PencilMarks

/// Everything that makes two puzzles the same one. Category ids are fresh
/// each time, so they are left out.
private struct Fingerprint: Hashable {
    let title: String
    let categoryNames: [String]
    let items: [[String]]
    let clueTexts: [String]
    let clues: [GridClue]
    let themeID: String?

    init(_ puzzle: GeneratedPuzzle) {
        title = puzzle.draft.title
        categoryNames = puzzle.draft.categories.map(\.name)
        items = puzzle.draft.categories.map(\.items)
        clueTexts = puzzle.draft.clueTexts
        clues = puzzle.clues
        themeID = puzzle.themeID
    }
}

private func make(_ categories: Int, _ items: Int, _ level: PuzzleDifficulty,
                  _ seed: UInt64, theme: String? = nil) throws -> GeneratedPuzzle {
    try PuzzleGenerator.generate(GeneratorRequest(categoryCount: categories, itemCount: items,
                                                  difficulty: level, seed: seed, themeID: theme))
}

struct GeneratorDeterminismTests {
    @Test(arguments: [(3, 3), (3, 8), (4, 5), (6, 4)], PuzzleDifficulty.allCases)
    func theSameRequestGivesTheSamePuzzle(size: (Int, Int), level: PuzzleDifficulty) throws {
        for seed: UInt64 in [0, 12345, .max] {
            let first = try make(size.0, size.1, level, seed)
            let second = try make(size.0, size.1, level, seed)
            #expect(Fingerprint(first) == Fingerprint(second), "seed \(seed)")
            #expect(first.grade == second.grade && first.attempts == second.attempts)
        }
    }

    @Test func differentSeedsGiveDifferentPuzzles() throws {
        let puzzles = try (1...30).map { try make(4, 4, .medium, UInt64($0)) }
        #expect(Set(puzzles.map(\.clues)).count == 30)
        #expect(Set(puzzles.map { Fingerprint($0).items }).count > 20)
        #expect(Set(puzzles.map(\.draft.title)).count > 3)
        #expect(Set(puzzles.map(\.themeID)).count > 1)
    }

    @Test(arguments: [1, 2, 3, 4, 5] as [UInt64])
    func namesDoNotDependOnTheLevel(seed: UInt64) throws {
        let all = try PuzzleDifficulty.allCases.map { Fingerprint(try make(4, 4, $0, seed)) }
        #expect(all.allSatisfy { $0.title == all[0].title && $0.categoryNames == all[0].categoryNames })
        #expect(all.allSatisfy { $0.items == all[0].items && $0.themeID == all[0].themeID })
    }

    @Test func theAskedForThemeIsUsed() throws {
        for theme in ThemeBank.all {
            let puzzle = try make(6, 3, .easy, 3, theme: theme.id)
            #expect(puzzle.themeID == theme.id)
            #expect(theme.titles.contains(puzzle.draft.title))
            #expect(puzzle.draft.categories.first?.name == theme.lead.name)
        }
    }

    /// A debug build is many times slower than the app people run, so the
    /// bound is loose. Counts this thread's own processor time, so other
    /// tests running alongside do not fail it.
    @Test(arguments: PuzzleDifficulty.allCases)
    func theLargestSizeFinishesInReasonableTime(level: PuzzleDifficulty) throws {
        for seed: UInt64 in 101...105 {
            let start = clock_gettime_nsec_np(CLOCK_THREAD_CPUTIME_ID)
            _ = try make(6, 8, level, seed)
            let seconds = Double(clock_gettime_nsec_np(CLOCK_THREAD_CPUTIME_ID) - start) / 1e9
            #expect(seconds < 10, "seed \(seed) took \(seconds) s")
        }
    }
}
