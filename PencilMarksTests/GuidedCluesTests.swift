// Tests the clues of a puzzle put together from photos, what a photo is taken
// for, old names left in clues, and the choices of the last puzzle.

import Foundation
import Testing
@testable import PencilMarks

struct GuidedCluesTests {
    // MARK: A name left in a clue

    @Test func anOldNameInAClueIsFoundAndNothingIsRewritten() throws {
        var work = Guided.ready(clues: "1. Ada was in the Attic today.\n2. Ben never had the Rope.\n3. The Attic was cold at night.")
        #expect(work.staleNames.isEmpty)
        let places = work.inPuzzle[1]
        work.edit(places.id) { $0.changeItem(Guided.id(of: "Attic", in: places), name: "Loft") }
        #expect(work.staleNames == [GuidedStaleName(clue: 0, name: "Attic"), GuidedStaleName(clue: 2, name: "Attic")])
        #expect(work.staleNames[0].text == "Clue 1 still says Attic")
        #expect(work.clues.texts[0] == "Ada was in the Attic today.")
        #expect(work.blocks(lists: []).isEmpty, "it never stops saving")

        work.setClue(at: 0, to: "Ada was in the Loft today.")
        #expect(work.staleNames.map(\.clue) == [2])
        work.edit(places.id) { $0.changeItem(Guided.id(of: "Attic", in: places), name: "Attic") }
        #expect(work.staleNames == [GuidedStaleName(clue: 0, name: "Loft")], "Attic is in the puzzle again, and Loft is not")
    }

    @Test func aNameIsNotFoundInsideALongerWordOrName() throws {
        var work = Guided.ready(clues: "1. Ann's Anniversary was in the Annex that day.\n2. Ann Lee had the Rope on Monday.")
        let people = work.inPuzzle[0]
        work.edit(people.id) { $0.changeItem(Guided.id(of: "Ada", in: people), name: "Ann") }
        work.edit(people.id) { $0.changeItem(Guided.id(of: "Ben", in: people), name: "Ann Lee") }
        work.edit(people.id) { $0.changeItem(Guided.id(of: "Ada", in: people), name: "Zed") }
        // "Ann" left the puzzle; "Ann Lee" is in it.
        #expect(work.staleNames == [GuidedStaleName(clue: 0, name: "Ann")], "not Anniversary, not Annex, and not the Ann of Ann Lee")
    }

    @Test func anUntickedOrRemovedNameCountsAsOld() throws {
        var work = Guided.ready()
        let things = work.inPuzzle[2]
        work.edit(things.id) { $0.setTicked(false, Guided.id(of: "Rope", in: things)) }
        #expect(work.staleNames == [GuidedStaleName(clue: 1, name: "Rope")])
        work.remove(work.inPuzzle[1].id)
        #expect(work.staleNames.map(\.name) == ["Attic", "Rope"])
    }

    // MARK: Clues

    @Test func changingOneClueKeepsTheOthersAndTheTitle() {
        var clues = GuidedClues()
        clues.take("The Late Supper\n1. Ada was in the Attic today.\n2. Ben never had\nthe Rope.\n3. Cy had the Lamp all day.")
        #expect(clues.split == .numbers)
        clues.setClue(at: 1, to: "Ben had\nthe Bell.")
        #expect(clues.texts == ["Ada was in the Attic today.", "Ben had the Bell.", "Cy had the Lamp all day."])
        #expect(clues.title == "The Late Supper")
        clues.setClue(at: 0, to: " ")
        #expect(clues.texts == ["Ben had the Bell.", "Cy had the Lamp all day."], "an emptied clue is removed")
        clues.setClue(at: 7, to: "Nothing")
        #expect(clues.texts.count == 2)
    }

    @Test func aSecondCluePageGoesAfterTheFirstAndAgainReplaces() {
        var clues = GuidedClues()
        clues.take("1. Ada was in the Attic today.\n2. Ben never had the Rope.")
        clues.take("3. Cy had the Lamp all day.")
        #expect(clues.texts.count == 3)
        clues.take("• Dot was not in the Hall.\n• Ada had the Key.", replacing: true)
        #expect(clues.texts == ["Dot was not in the Hall.", "Ada had the Key."])
        #expect(clues.split == .bullets)
    }

    @Test(arguments: ["CLUES & EVIDENCE", "Clues and Statements", "CLUES 8 EVIDENCE", "The Clues:", "Evidence", "Hints"])
    func aHeadingOverTheCluesIsNoNameForThePuzzle(heading: String) {
        var work = GuidedImport()
        work.takeClues(heading + "\n• Ada was in the Attic today.\n• Ben never had the Rope.")
        #expect(work.name.isEmpty, "the person is asked for one")
        #expect(work.clues.texts == ["Ada was in the Attic today.", "Ben never had the Rope."])
        #expect(ImportDraftBuilder.draft(from: heading + "\n1. Ada came.\n2. Ben left.").title.isEmpty)
        work.takeClues("The Garden Party\n" + heading + "\n1. Ada came.\n2. Ben left.", replacing: true)
        #expect(work.name == "The Garden Party", "a real title over the heading still is")
    }

    @Test func otherLinesAreNoHeading() {
        #expect(PageParts.heading("Statements & Evidence") == .statement)
        for line in ["Clues in the Attic", "The Evidence Room", "Clues 12", "The", "Statement: Ada came."] { #expect(PageParts.heading(line) == nil) }
    }

    // MARK: What a photo is

    @Test func numberedSentencesAreCluesAndAnyOtherTextIsAListOfItems() {
        let clues = GuidedRead(text: "1. Ada was in the Attic today.\n2. Ben never had the Rope.")
        #expect(clues.kind(lists: []) == .clues(lineCount: 2))
        guard case .category(let numbered) = GuidedRead(text: "1. Ada\n2. Ben\n3. Cy").kind(lists: []),
              case .category(let plain) = GuidedRead(text: "Ada\nBen\nCy").kind(lists: []) else {
            Issue.record("lists of names were expected")
            return
        }
        #expect(numbered.items.map(\.name) == ["Ada", "Ben", "Cy"], "a numbered list of names is no clue page")
        #expect(plain.items.map(\.name) == ["Ada", "Ben", "Cy"])
        #expect(plain.category.isEmpty, "the category's name is never guessed")
        #expect(GuidedRead(text: " \n").kind(lists: []) == .nothing)
    }

    @Test func aCluePageAloneIsAskedAboutAndAmongOthersWaitsForTheClueStep() throws {
        let read = GuidedRead(text: "1. Ada was in the Attic today.\n2. Ben never had the Rope.")
        var work = GuidedImport()
        let alone = GuidedPhoto(purpose: .category)
        work.waiting = [alone]
        guard case .asked(let page) = work.take(read, for: alone, lists: []) else {
            Issue.record("the person is asked what the page is")
            return
        }
        #expect(work.waiting.isEmpty)
        #expect(work.clues.text.isEmpty)
        #expect(work.nextStep(lists: []) == .decide(page))
        var asCategory = work
        let made = asCategory.useAsCategory(page)
        let id = try #require(made)
        #expect(asCategory.category(id)?.found.items.count == 2)
        work.useForClues(page)
        #expect(work.clues.texts.count == 2 && work.unknownPages.isEmpty)

        var several = GuidedImport()
        #expect(several.take(read, for: GuidedPhoto(purpose: .category, isAlone: false), lists: []) == .clues(count: 2))
        #expect(several.clues.state == .notYet, "they wait for the clue step")
    }

    @Test func aPhotoOfTheRestJoinsItsCategoryAndPhotoAgainReplacesIt() throws {
        var work = GuidedImport()
        let id = Guided.check(Guided.read("People", ["Ada", "Ben"], hair: ["Red", "Grey"]), in: &work)
        let rest = GuidedRead(text: "Cy\nDot\nada")
        #expect(work.take(rest, for: GuidedPhoto(purpose: .rest(of: id)), lists: []) == .category(id))
        var category = try #require(work.category(id))
        #expect(category.tickedNames == ["Ada", "Ben", "Cy", "Dot"], "one it has already is not added twice")
        #expect(category.name == "People")

        _ = work.next(id, lists: [])
        #expect(work.take(GuidedRead(text: "Eve\nFay\nGus"), for: GuidedPhoto(purpose: .again(id)), lists: []) == .category(id))
        category = try #require(work.category(id))
        #expect(category.tickedNames == ["Eve", "Fay", "Gus"])
        #expect(!category.isIn, "the new reading is checked again")
        #expect(work.categories.count == 1)
    }

    @Test func noWordsChangesNothing() {
        var work = Guided.ready()
        let before = work
        #expect(work.take(GuidedRead(text: ""), for: GuidedPhoto(purpose: .cluesAgain), lists: []) == .noWords)
        #expect(work.take(GuidedRead(text: ""), for: GuidedPhoto(purpose: .again(work.inPuzzle[0].id)), lists: []) == .noWords)
        #expect(work == before, "the old reading stays")
    }

    // MARK: The last puzzle

    private func series(people: [String] = Guided.people + ["Eve"]) -> PuzzleSeries {
        PuzzleSeries(name: "Manor", lists: [SeriesList(name: "People", items: people), SeriesList(name: "Places", items: Guided.places),
                                           SeriesList(name: "Things", items: Guided.things)])
    }

    private var lastCategories: [PuzzleCategory] {
        [PuzzleCategory(name: "people", items: Guided.people), PuzzleCategory(name: "Places", items: Guided.places),
         PuzzleCategory(name: "Pets", items: ["Cat", "Dog", "Hen", "Pig"])]
    }

    @Test func theLastPuzzleOffersOnlyWhatTheSeriesStillHas() {
        let last = LastPuzzleChoices(title: "Supper", categories: lastCategories, in: series())
        #expect(last.choices.map(\.list.name) == ["People", "Places"], "Pets is gone from the series")
        #expect(last.items(ofListNamed: "People") == Guided.people)
        let gone = LastPuzzleChoices(title: "Supper", categories: lastCategories, in: series(people: ["Ada", "Ben", "Cy"]))
        #expect(gone.choices.map(\.list.name) == ["Places"], "a category with an item gone is not offered")
    }

    @Test func useAllAddsAllAndUseRestThoseNotInYet() throws {
        let series = series()
        let last = LastPuzzleChoices(title: "Supper", categories: lastCategories, in: series)
        var work = GuidedImport()
        #expect(last.buttonTitle(for: work) == "Use All 2")
        #expect(work.use(last) == 2)
        #expect(work.inPuzzle.map(\.tickedNames) == [Guided.people, Guided.places])
        #expect(work.inPuzzle[0].found.items.count == 5, "the page still shows every saved item")
        #expect(last.buttonTitle(for: work) == nil)
        #expect(work.use(last) == 0)

        var partly = GuidedImport()
        partly.use(Guided.places, of: series.lists[1])
        #expect(last.buttonTitle(for: partly) == "Use Rest")
        #expect(last.offered(to: partly).map(\.list.name) == ["People"])
    }

    @Test func theLastPuzzlesCategoriesOfAnotherNumberAreNotOffered() {
        let last = LastPuzzleChoices(title: "Supper", categories: lastCategories, in: series())
        var work = GuidedImport()
        _ = work.next(Guided.check(Guided.read("Things", ["Key", "Rope", "Lamp"]), in: &work), lists: [])
        #expect(last.offered(to: work).isEmpty)
        #expect(work.use(last) == 0)
    }
}
