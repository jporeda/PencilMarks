// Clue sentences: the design's example sentences word for word, then every
// clue of many made puzzles names the right things and leaves nothing unfilled.

import Foundation
import Testing
@testable import PencilMarks

/// The design's bake sale names: Ada, Ben, Cora / Scones, Cupcakes, Brownies
/// and so on, with arrival times last.
private let bakeSale = PuzzleVocabulary(
    entityPlural: "people",
    categories: [
        PuzzleCategory(name: "Baker", items: ["Ada", "Ben", "Cora"]),
        PuzzleCategory(name: "Bake", items: ["Scones", "Cupcakes", "Brownies"]),
        PuzzleCategory(name: "Tablecloth", items: ["Red", "Blue", "Green"]),
        PuzzleCategory(name: "Arrived", items: ["9 am", "10 am", "11 am"])
    ],
    lowercasedInClues: [false, true, true, false],
    phrases: [
        CategoryPhrases(subject: "{item}", positive: "is {item}", negative: "is not {item}",
                        either: "is {a} or {b}"),
        CategoryPhrases(subject: "the person who baked the {item}", positive: "baked the {item}",
                        negative: "did not bake the {item}", either: "baked the {a} or the {b}"),
        CategoryPhrases(subject: "the person with the {item} tablecloth",
                        positive: "had the {item} tablecloth",
                        negative: "did not have the {item} tablecloth",
                        either: "had the {a} or the {b} tablecloth"),
        CategoryPhrases(subject: "the person who arrived at {item}", positive: "arrived at {item}",
                        negative: "did not arrive at {item}", either: "arrived at {a} or {b}")
    ],
    comparisons: ComparisonPhrases(lower: "{a} arrived earlier than {b}",
                                   higher: "{a} arrived later than {b}",
                                   exactlyHigher: "{a} arrived {gap} after {b}",
                                   exactlyLower: "{a} arrived {gap} before {b}",
                                   apart: "{a} and {b} arrived exactly {gap} apart"),
    gapTexts: ["one hour", "two hours"])

/// Whether `word` appears as a whole word or phrase.
private func mentions(_ text: String, _ word: String) -> Bool {
    var search = text.startIndex..<text.endIndex
    while let found = text.range(of: word, range: search) {
        let before = found.lowerBound == text.startIndex ? " " : text[text.index(before: found.lowerBound)]
        let after = found.upperBound == text.endIndex ? " " : text[found.upperBound]
        if !(before.isLetter || before.isNumber) && !(after.isLetter || after.isNumber) { return true }
        search = text.index(after: found.lowerBound)..<text.endIndex
    }
    return false
}

struct ClueWordingTests {
    @Test(arguments: [
        (GridClue.same(ref(0, 0), ref(1, 0)), 0, "Ada baked the scones."),
        (.same(ref(1, 0), ref(2, 0)), 0, "The person who baked the scones had the red tablecloth."),
        (.different(ref(0, 0), ref(2, 1)), 0, "Ada did not have the blue tablecloth."),
        (.either(subject: ref(0, 1), ref(1, 1), ref(1, 2)), 0, "Ben baked the cupcakes or the brownies."),
        (.allDifferent([ref(0, 0), ref(1, 0), ref(2, 2)]), 0,
         "These are three different people: Ada; the one who baked the scones; "
            + "and the one with the green tablecloth."),
        (.before(ref(2, 0), ref(0, 2), orderedBy: 3), 0,
         "The person with the red tablecloth arrived earlier than Cora."),
        (.before(ref(2, 0), ref(0, 2), orderedBy: 3), 1,
         "Cora arrived later than the person with the red tablecloth."),
        (.exactly(ref(0, 1), ref(1, 0), steps: 2, orderedBy: 3), 0,
         "The person who baked the scones arrived two hours after Ben."),
        (.exactly(ref(0, 1), ref(1, 0), steps: 2, orderedBy: 3), 1,
         "Ben arrived two hours before the person who baked the scones."),
        (.adjacent(ref(0, 0), ref(1, 1), orderedBy: 3), 0,
         "Ada and the person who baked the cupcakes arrived exactly one hour apart.")
    ])
    func writesTheDesignsSentences(clue: GridClue, variant: Int, expected: String) {
        #expect(ClueWording.text(for: clue, in: bakeSale, variant: variant) == expected)
    }

    @Test(arguments: generatorSweep)
    func everyClueNamesItsItemsAndLeavesNothingUnfilled(request: GeneratorRequest) async throws {
        let puzzle = try await SweepPuzzles.shared.puzzle(request)
        let theme = try #require(ThemeBank.theme(id: puzzle.themeID ?? ""))
        let lowercased = ([theme.lead] + theme.others).filter(\.lowercasedInClues).map(\.name)
        let categories = puzzle.draft.categories
        for (clue, text) in zip(puzzle.clues, puzzle.draft.clueTexts) {
            #expect(text.first?.isUppercase == true && text.hasSuffix("."), "\(text)")
            #expect(!text.hasSuffix("..") && !text.contains("  "), "\(text)")
            #expect(!text.contains("{") && !text.contains("}") && !text.contains("Optional("), "\(text)")
            #expect(!mentions(text, "nil"), "\(text)")
            for item in clue.testRefs {
                let category = categories[item.category]
                let name = category.items[item.item]
                let written = lowercased.contains(category.name) ? name.lowercased() : name
                // The first letter of the sentence is capitalised whatever the name.
                let capitalised = written.prefix(1).uppercased() + written.dropFirst()
                #expect(mentions(text, written) || (text.hasPrefix(capitalised) && mentions(text, capitalised)),
                        "\(written) is missing from: \(text)")
            }
        }
    }

    /// The options are stored in item order, so the true one must not always be first.
    @Test func theTrueOptionOfAnEitherClueIsNotAlwaysFirst() throws {
        var first = 0
        var total = 0
        for seed: UInt64 in 1...40 {
            let request = GeneratorRequest(categoryCount: 4, itemCount: 4, difficulty: .easy, seed: seed)
            let puzzle = try PuzzleGenerator.generate(request)
            let solutions = GridSolver.solve(shape: request.shape, clues: puzzle.clues).solutions
            let answer = try #require(solutions.first)
            for case let .either(subject, option, _) in puzzle.clues {
                total += 1
                if TestChecker.holds(.same(subject, option), answer.items) { first += 1 }
            }
        }
        try #require(total >= 30, "too few either clues to judge: \(total)")
        #expect((total / 4)...(total * 3 / 4) ~= first, "\(first) of \(total)")
    }
}
