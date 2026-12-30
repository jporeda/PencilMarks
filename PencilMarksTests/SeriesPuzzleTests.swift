// Tests puzzles made from a series: the choices offered, the names and
// clues that come out, and that each has one answer, checked by a solver
// written apart from the app's own.

import Foundation
import SwiftData
import Testing
@testable import PencilMarks

struct SeriesPuzzleTests {
    private func list(_ name: String, _ count: Int) -> SeriesList {
        SeriesList(name: name, items: (0..<count).map { "\(name.prefix(2))\($0)" })
    }

    private func series(_ counts: [Int]) -> PuzzleSeries {
        let names = ["People", "Rooms", "Things", "Drinks", "Hats", "Pets", "Songs"]
        return PuzzleSeries(name: "Manor", lists: zip(names, counts).map { list($0, $1) })
    }

    // MARK: Choices

    @Test func theAppSaysWhatIsMissing() throws {
        let none = try #require(SeriesPuzzleForm.whatIsMissing(in: series([])))
        #expect(none.contains("none so far"))
        #expect(SeriesPuzzleForm.whatIsMissing(in: series([5, 3, 2]))?.contains("2 so far") == true)
        #expect(SeriesPuzzleForm.whatIsMissing(in: series([3, 3, 3])) == nil)
    }

    @Test func itStartsWithFourUsableCategoriesAndASizeTheyAllHave() {
        let form = SeriesPuzzleForm(series: series([2, 5, 3, 6, 6, 6]))
        #expect(form.chosen == Set(form.series.lists[1...4].map(\.id)))
        #expect(form.itemCountRange == 3...3)
        #expect(form.itemCount == 3)
        #expect(form.isReady)
        #expect(!form.canToggle(form.series.lists[0]), "too few items")
    }

    @Test func theSizeFollowsTheChosenCategories() {
        var form = SeriesPuzzleForm(series: series([9, 9, 9, 3]))
        form.toggle(form.series.lists[3])
        #expect(form.itemCountRange == 3...8)
        form.itemCount = 8
        form.toggle(form.series.lists[3])
        #expect(form.itemCount == 3)
        form.toggle(form.series.lists[0])
        form.toggle(form.series.lists[1])
        #expect(!form.isReady, "two categories are not enough")
    }

    @Test func noMoreThanSixCanBeChosen() {
        var form = SeriesPuzzleForm(series: series(Array(repeating: 4, count: 7)))
        form.series.lists.forEach { if !form.chosen.contains($0.id) { form.toggle($0) } }
        #expect(form.chosen.count == 6)
        #expect(!form.canToggle(form.series.lists[6]))
    }

    @Test func theLimitsSayWhy() {
        var form = SeriesPuzzleForm(series: series([9, 5, 4, 4, 9]))
        #expect(form.itemLimitText == "Things has 4 items, so 4 is the most.")
        let texts = form.chosenLists.map { form.pickLimitText(for: $0) }
        #expect(texts.first == "You can pick up to 4 from \(form.chosenLists[0].name).", "about the page's own category")
        #expect(texts.last == .some(nil), "all 4 can be picked, so there is nothing to say")
        form.toggle(form.series.lists[2])
        form.toggle(form.series.lists[3])
        form.toggle(form.series.lists[1])
        #expect(form.itemLimitText == nil, "8 is the most any puzzle has")
        #expect(form.categoryLimitText == nil)

        var six = SeriesPuzzleForm(series: series(Array(repeating: 9, count: 7)))
        six.series.lists.forEach { if !six.chosen.contains($0.id) { six.toggle($0) } }
        #expect(six.categoryLimitText == "6 is the most. Untick one to choose another.")
        var all = SeriesPuzzleForm(series: series([9, 9, 9, 9, 9, 9, 2]))
        all.series.lists.forEach { if !all.chosen.contains($0.id) { all.toggle($0) } }
        #expect(all.categoryLimitText == nil, "there is no other to choose")
    }

    // MARK: Picking items

    @Test func pickedItemsAreAlwaysInThePuzzleAndTheRestAreRandom() throws {
        var form = SeriesPuzzleForm(series: series([6, 6, 6]))
        let people = form.series.lists[0]
        form.pick("Pe1", in: people)
        form.pick("Pe4", in: people)
        #expect(form.itemsText(for: people) == "Pe1, Pe4 and\u{a0}2\u{a0}at\u{a0}random")
        #expect(form.itemsText(for: form.series.lists[1]) == "4 at random")
        var seen: Set<[String]> = []
        for seed in 0..<12 {
            let items = try PuzzleGenerator.generate(form.request(seed: UInt64(seed))).draft.categories[0].items
            #expect(items.count == 4 && items.contains("Pe1") && items.contains("Pe4"))
            seen.insert(items)
        }
        #expect(seen.count > 1, "the other two change")
        form.pickNone(in: people)
        #expect(form.pickedItems(in: people).isEmpty)
    }

    @Test func thePuzzleGrowsForItemsPickedButNotPastTheShortestCategory() {
        var form = SeriesPuzzleForm(series: series([8, 5, 8, 4]))
        let people = form.series.lists[0]
        form.toggle(form.series.lists[3])
        for item in people.items.prefix(6) { form.pick(item, in: people) }
        #expect(form.pickedItems(in: people).count == 5, "Rooms has 5")
        #expect(form.itemCount == 5 && form.itemCountRange == 5...5)
        #expect(!form.canPick("Pe7", in: people) && form.canPick("Pe0", in: people))
        #expect(!form.canToggle(form.series.lists[3]), "4 items are too few now")
        #expect(form.itemsNeeded == 5)
        #expect(form.itemsText(for: form.series.lists[1]) == "All 5")
        #expect(form.list(after: people) == form.series.lists[1])
        #expect(form.list(after: form.series.lists[2]) == nil)
    }

    // MARK: What comes out

    /// Small sizes, where every possible answer can be tried.
    @Test(arguments: [(3, 3), (3, 4), (4, 3)], 1...6)
    func aMadePuzzleHasExactlyOneAnswer(size: (Int, Int), seed: Int) throws {
        for level in [PuzzleDifficulty.easy, .hard] where PuzzleGenerator.canMake(level, itemCount: size.1) {
            let lists = series(Array(repeating: 6, count: size.0)).lists
            let puzzle = try PuzzleGenerator.generate(SeriesGeneratorRequest(
                title: "Manor", lists: lists, itemCount: size.1, difficulty: level, seed: UInt64(seed)))
            let all = TestChecker.allAnswers(categories: size.0, items: size.1)
            #expect(TestChecker.answers(to: puzzle.clues, from: all).count == 1)
            #expect(puzzle.clues.allSatisfy { !$0.isOrdered }, "a series has no order")
        }
    }

    @Test(arguments: [(3, 8), (6, 3), (6, 8)], [PuzzleDifficulty.easy, .hard])
    func largeOnesAreSoundAndNameOnlyTheSeriesItems(size: (Int, Int), level: PuzzleDifficulty) throws {
        guard PuzzleGenerator.canMake(level, itemCount: size.1) else { return }
        let lists = series(Array(repeating: 9, count: size.0)).lists
        let puzzle = try PuzzleGenerator.generate(SeriesGeneratorRequest(
            title: "Manor", lists: lists, itemCount: size.1, difficulty: level, seed: 5))
        #expect(puzzle.draft.problems.isEmpty)
        #expect(puzzle.draft.categories.map(\.name) == lists.map(\.name))
        for (category, list) in zip(puzzle.draft.categories, lists) {
            #expect(category.items.count == size.1)
            #expect(Set(category.items).isSubset(of: list.items))
        }
        let shape = GridShape(categoryCount: size.0, itemCount: size.1)
        #expect(GridSolver.solve(shape: shape, clues: puzzle.clues).status == .unique)
        #expect(puzzle.draft.clueTexts.allSatisfy { $0.count > 5 && !$0.contains("{") })
    }

    @Test func mostHardRequestsComeOutHard() throws {
        let lists = series([6, 6, 6, 6]).lists
        let hard = try (1...8).filter { seed in
            try PuzzleGenerator.generate(SeriesGeneratorRequest(
                title: "M", lists: lists, itemCount: 4, difficulty: .hard, seed: UInt64(seed))).matchesRequest
        }
        #expect(hard.count >= 6)
    }

    @Test func aFormWithSmallCategoriesNeverAsksForHard() {
        let form = SeriesPuzzleForm(series: series([3, 3, 3]))
        #expect(Set((0..<50).map { form.request(seed: $0).difficulty }) == [.easy])
        let larger = SeriesPuzzleForm(series: series([4, 4, 4]))
        #expect(Set((0..<50).map { larger.request(seed: $0).difficulty }) == [.easy, .hard])
    }

    // MARK: Wording

    @Test func cluesSayOnlyWhatGoesWithWhat() {
        let lists = [SeriesList(name: "People", items: ["Ada", "Rose", "Cy"]),
                     SeriesList(name: "Flowers", items: ["Rose", "Lily", "Iris"]),
                     SeriesList(name: "Rooms", items: ["Attic", "Den", "Hall"])]
        var random = SeededRandom(seed: 1)
        let words = PuzzleNaming.names(from: lists, title: "M", itemCount: 3, using: &random).vocabulary
        func text(_ clue: GridClue) -> String { ClueWording.text(for: clue, in: words, variant: 0) }
        #expect(text(.same(ref(0, 0), ref(2, 0))) == "Ada goes with Attic.")
        #expect(text(.different(ref(0, 0), ref(1, 0))) == "Ada does not go with Rose (Flowers).")
        #expect(text(.either(subject: ref(0, 1), ref(2, 0), ref(2, 1))) == "Rose (People) goes with Attic or Den.")
        #expect(text(.allDifferent([ref(0, 0), ref(1, 1), ref(2, 2)]))
                == "No two of these go together: Ada, Lily and Hall.")
    }
}

@MainActor
struct SeriesPuzzleStorageTests {
    @Test func madePuzzlesAreNumberedAndStayInTheirSeries() throws {
        let container = try PuzzleStore.makeContainer(inMemory: true)
        let store = PuzzleStore(context: container.mainContext)
        let lists = ["People", "Rooms", "Things"].map { name in
            SeriesList(name: name, items: (0..<4).map { "\(name) \($0)" })
        }
        let record = try store.createSeries(named: "Manor", lists: lists)
        let before = try record.series()
        for seed in 1...2 {
            let request = SeriesPuzzleForm(series: before).request(seed: UInt64(seed))
            try store.createMadePuzzle(from: PuzzleGenerator.generate(request), in: record)
        }
        #expect(try store.puzzles(in: record).map(\.title) == ["Manor 1", "Manor 2"])
        #expect(try record.series() == before, "making a puzzle does not change the setup")
    }

    @Test func numberingUsesTheFirstFreeNumber() {
        #expect(MadeTitle.numbered("Manor", among: ["manor 1", "Manor 3"]) == "Manor 2")
    }
}

private extension GridClue {
    /// Whether the clue compares places in an order.
    var isOrdered: Bool {
        switch self {
        case .before, .adjacent, .exactly: true
        case .same, .different, .either, .allDifferent: false
        }
    }
}
