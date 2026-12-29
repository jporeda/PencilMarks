// Tests what the pages of the guided photo import show and keep: the puzzle
// page's rows, the boxes that ask for words, the page to show when what it
// names is gone, and the words of the question about unnamed values.

import Foundation
import Testing
@testable import PencilMarks

struct GuidedPagesTests {
    private static let clueText = "1. Ada was in the Attic today.\n2. Ben never had the Rope."

    /// People, Places and Things in the puzzle, and nothing decided about the clues.
    private func three() -> GuidedImport {
        var work = GuidedImport()
        for (name, items) in [("People", Guided.people), ("Places", Guided.places), ("Things", Guided.things)] {
            _ = work.next(Guided.check(Guided.read(name, items), in: &work), lists: [])
        }
        return work
    }

    private func afterRestart(_ work: GuidedImport) throws -> GuidedImport {
        try JSONDecoder().decode(GuidedImport.self, from: JSONEncoder().encode(work))
    }

    // MARK: The puzzle page's rows

    @Test func anEmptyPuzzleShowsThreeCategoriesToComeAndTheClues() {
        let rows = GuidedImport().puzzleRows(lists: [])
        #expect(rows.map(\.title) == ["Category 1", "Category 2", "Category 3", "Clues", "Statements"])
        #expect(rows.map(\.mark) == [.now(1), .later(2), .later(3), .cluesLater, .cluesLater])
        #expect(rows[0].detail == "People, places, things and so on" && rows[0].spoken == "Category 1, next")
        #expect(rows[3].detail == "After the last category" && rows.allSatisfy { $0.action == nil })
    }

    @Test func aPhotoBeingReadShowsInItsRow() {
        var work = GuidedImport()
        work.waiting = [GuidedPhoto(purpose: .category)]
        let rows = work.puzzleRows(lists: [])
        #expect(rows.map(\.mark) == [.reading(1), .later(2), .later(3), .cluesLater, .cluesLater] && rows[0].detail == "Reading the photo")
    }

    @Test func doneCategoriesSayTheirItemsAndTheFourthIsAsked() {
        let work = three()
        let rows = work.puzzleRows(lists: [])
        #expect(rows.map(\.title) == ["People", "Places", "Things", "Is there a category 4?", "Clues", "Statements"])
        #expect(rows[0].mark == .done && rows[0].detail == "Ada, Ben, Cy, Dot")
        #expect(rows[0].spoken == "People, done, 4 items, Ada, Ben, Cy, Dot")
        #expect(rows[0].action == .open(.category(work.inPuzzle[0].id)), "a tap opens it to fix")
        #expect(rows[3].pill == .init(title: "No, Go to Clues", action: .goToClues) && rows[3].spoken.hasPrefix("Category 4, next"))
        #expect(rows[3].isNow && !rows[0].isNow)
    }

    @Test func afterGoToCluesNoCategoryIsAskedAndCluesCanBeSkipped() {
        var work = three()
        work.goToClues()
        var rows = work.puzzleRows(lists: [])
        #expect(rows.map(\.title) == ["People", "Places", "Things", "Clues", "Statements"])
        #expect(rows[3].mark == .cluesNow && rows[3].detail == "Can be added later" && rows[3].pill?.action == .skipClues)
        work.skipClues()
        rows = work.puzzleRows(lists: [])
        #expect(rows[3].mark == .done && rows[3].detail == "None. They can be added later." && rows[3].pill == nil)
        #expect(rows[4].mark == .cluesNow && rows[4].pill == .init(title: "No Statements", action: .skipStatements))
        work.skipStatements()
        rows = work.puzzleRows(lists: [])
        #expect(rows[4].mark == .done && rows[4].detail == "None. They can be added later." && !rows.contains(where: \.isNow))
    }

    @Test func theCluesAreOfferedFromTheFirstCategory() {
        var work = GuidedImport()
        _ = work.next(Guided.check(Guided.read("People", Guided.people), in: &work), lists: [])
        var rows = work.puzzleRows(lists: [])
        #expect(rows.map(\.title) == ["People", "Category 2", "Category 3", "Clues", "Statements"])
        #expect(rows[3].pill == .init(title: "Go to Clues", action: .goToClues) && !rows[3].isNow)
        work.goToClues()
        rows = work.puzzleRows(lists: [])
        #expect(rows.map(\.mark) == [.done, .later(2), .later(3), .cluesNow, .cluesLater])
        work.takeClues("1. Ada likes tea.\nSTATEMENTS\nBen: I like tea.\nCy: I don't.")
        work.useClues()
        rows = work.puzzleRows(lists: [])
        #expect(rows.map(\.mark) == [.done, .now(2), .later(3), .done, .done], "then the categories go on")
        #expect(rows[3].detail == "1 clue" && rows[4].detail == "2 statements")
    }

    @Test func aCategoryWithTheWrongNumberSaysHowManyMore() {
        var work = three()
        let id = Guided.check(Guided.read("Suppers", ["Pie", "Soup", "Stew", "Cake", "Loaf"]), in: &work)
        work.useCount(from: id)
        _ = work.next(id, lists: [])
        let rows = work.puzzleRows(lists: [])
        #expect(rows.prefix(4).map(\.mark) == [.wrong, .wrong, .wrong, .done])
        #expect(rows[0].warning == "1 more needed" && rows[0].spoken == "People, needs a look, 4 items, Ada, Ben, Cy, Dot, 1 more needed")
    }

    @Test func aCategoryToCheckAndANameLeftInAClueShowInTheirRows() throws {
        var work = Guided.ready(clues: Self.clueText)
        let places = try #require(work.inPuzzle.first { $0.name == "Places" })
        work.edit(places.id) { $0.changeItem(Guided.id(of: "Attic", in: places), name: "Loft") }
        let id = Guided.check(Guided.read("Suppers", ["Pie", "Soup", "Stew", "Cake"]), in: &work)
        let rows = work.puzzleRows(lists: [])
        #expect(rows.map(\.title) == ["People", "Places", "Things", "Suppers", "Clues", "Statements"])
        #expect(rows[3].mark == .now(4) && rows[3].detail == "To check" && rows[3].action == .open(.category(id)))
        #expect(rows[4].detail == "2 clues" && rows[4].warning == "Clue 1 still says Attic" && rows[4].action == .open(.clues))
        #expect(rows[1].detail == "Loft, Garden, Cellar, Hall")
    }

    // MARK: Boxes

    @Test func editItemChangesNameAndValuesOnDoneOnly() throws {
        var work = GuidedImport()
        let id = Guided.check(Guided.read("People", Guided.people, hair: ["Red", "Grey", "Black", "Fair"]), in: &work)
        let category = try #require(work.category(id))
        let item = Guided.id(of: "Dot", in: category)
        work.open(.item(id, item))
        #expect(work.place == .editItem(id, item) && work.box == .item(id, item) && work.boxTitle == "Edit Item")
        let fields = work.boxFields
        #expect(fields.map(\.label) == ["Item name", "Hair"] && fields.map { work.boxText($0) } == ["Dot", "Fair"])
        work.setBoxText("Dottie", for: fields[0])
        work.setBoxText("White", for: fields[1])
        #expect(work.category(id)?.found.items.last?.name == "Dot", "nothing is taken before Done")

        var cancelled = work
        cancelled.closeBox()
        #expect(cancelled.place == .category(id) && cancelled.box == nil && cancelled.category(id)?.tickedNames == Guided.people)

        work.finishBox(lists: [])
        let changed = try #require(work.category(id)?.found.items.last)
        #expect(changed.name == "Dottie" && changed.values.values.first == "White")
        #expect(work.place == .category(id) && work.box == nil && work.typed.isEmpty)
    }

    @Test func aBoxSaysWhatStopsDoneAndThenDoesNothing() throws {
        var work = GuidedImport()
        let id = Guided.check(Guided.read("People", Guided.people), in: &work)
        let item = Guided.id(of: "Dot", in: try #require(work.category(id)))
        work.open(.item(id, item))
        work.setBoxText("  ", for: work.boxFields[0])
        #expect(work.boxProblem(lists: []) == "Every item needs a name.")
        work.setBoxText("ben", for: work.boxFields[0])
        #expect(work.boxProblem(lists: []) == "Two items can't both be called ben.")
        work.finishBox(lists: [])
        #expect(work.box == .item(id, item) && work.category(id)?.tickedNames == Guided.people, "the box stays open and nothing changed")
    }

    @Test func aBoxAndWhatIsTypedInItAreThereAfterTheAppWasClosed() throws {
        var work = GuidedImport()
        let id = Guided.check(Guided.read("", Guided.people), in: &work)
        work.open(.categoryName(id))
        work.setBoxText("Peop", for: work.boxFields[0])
        let again = try afterRestart(work)
        #expect(again.box == .categoryName(id) && again.boxText(again.boxFields[0]) == "Peop" && again.place == .category(id))
        var done = again
        done.setBoxText("People", for: done.boxFields[0])
        done.finishBox(lists: [])
        #expect(done.category(id)?.name == "People" && done.box == nil)
    }

    @Test func aNewItemIsAddedTickedAndANameTheListHasIsRefused() throws {
        var work = GuidedImport()
        let id = Guided.check(Guided.read("People", ["Ada", "Ben"]), in: &work)
        work.open(.newItem(id))
        #expect(work.boxProblem(lists: []) == "Type the item's name.")
        work.setBoxText("ada", for: work.boxFields[0])
        #expect(work.boxProblem(lists: []) == "ada is in the list already.")
        work.setBoxText("Cy", for: work.boxFields[0])
        work.finishBox(lists: [])
        #expect(work.category(id)?.tickedNames == ["Ada", "Ben", "Cy"] && work.box == nil)
    }

    @Test func aTypedCategoryTheSeriesHasOpensWithItsItems() throws {
        let list = SeriesList(name: "Places", items: Guided.places)
        var work = three()
        work.go(to: .saved)
        work.open(.newCategory)
        work.setBoxText("places", for: work.boxFields[0])
        #expect(work.boxProblem(lists: [list]) == "places is already in this puzzle.")
        work.setBoxText("Suppers", for: work.boxFields[0])
        work.finishBox(lists: [list])
        let typed = try #require(work.checking.first)
        #expect(typed.origin == .typed && typed.name == "Suppers" && work.place == .category(typed.id))

        var other = GuidedImport()
        other.open(.newCategory)
        other.setBoxText("places", for: other.boxFields[0])
        other.finishBox(lists: [list])
        let saved = try #require(other.checking.first)
        #expect(saved.origin == .saved && saved.found.items.map(\.name) == Guided.places && saved.tickedCount == 0,
                "its saved items are listed, and none is ticked for the person")
    }

    @Test func aClueIsChangedOrRemovedInItsBox() {
        var work = three()
        work.takeClues(Self.clueText)
        work.open(.clue(1))
        #expect(work.place == .editClue(1) && work.boxTitle == "Clue 2" && work.boxText(work.boxFields[0]) == "Ben never had the Rope.")
        work.setBoxText("Ben never had the Lamp.", for: work.boxFields[0])
        work.finishBox(lists: [])
        #expect(work.clues.texts == ["Ada was in the Attic today.", "Ben never had the Lamp."] && work.place == .clues)
        work.open(.clue(0))
        work.setBoxText("", for: work.boxFields[0])
        work.finishBox(lists: [])
        #expect(work.clues.texts == ["Ben never had the Lamp."], "an emptied clue is removed")
    }

    // MARK: Which page shows

    @Test func goingToAnotherPageClosesABoxAndKeepsAHalfTypedAnswer() throws {
        var found = Guided.read("People", Guided.people)
        found.questions = [.init(subject: .item(found.items[3].id), printed: "D0t")]
        var work = GuidedImport()
        let id = Guided.check(found, in: &work)
        let question = try #require(work.category(id)?.openQuestion)
        work.typed[GuidedImport.typedKey(for: question)] = "Dott"
        work.open(.newItem(id))
        #expect(work.typed.count == 1, "opening a box starts it empty")
        work.typed[GuidedImport.typedKey(for: question)] = "Dott"
        work.go(to: .puzzle)
        #expect(work.box == nil && work.typed == [GuidedImport.typedKey(for: question): "Dott"])
        work.go(to: .category(id))
        #expect(work.box == nil, "the box doesn't come back with the page")
        #expect(try afterRestart(work).typed == work.typed)
    }

    @Test func aPlaceWhoseThingIsGoneShowsTheNearestPageThatIsThere() throws {
        var found = Guided.read("People", Guided.people)
        found.questions = [.init(subject: .item(found.items[3].id), printed: "D0t")]
        var work = GuidedImport()
        let id = Guided.check(found, in: &work)
        work.place = .question(id)
        #expect(work.shownPlace == .question(id))
        work.edit(id) { $0.answered = 1 }
        #expect(work.shownPlace == .category(id), "an answered question shows the category")
        work.place = .editItem(id, UUID())
        #expect(work.shownPlace == .category(id) && work.box == nil)
        work.place = .differences(id)
        work.remove(id)
        #expect(work.shownPlace == .puzzle)
        work.place = .editClue(4)
        #expect(work.shownPlace == .clues)
        work.place = .unknownPage(UUID())
        #expect(work.shownPlace == .puzzle)
    }

    @Test func afterAPhotoIsCheckedTheNextOneThatWaitsIsShown() {
        var work = GuidedImport()
        let first = Guided.check(Guided.read("People", Guided.people), in: &work)
        let second = Guided.check(Guided.read("Places", Guided.places), in: &work)
        #expect(work.placeOfNext(lists: []) == .category(first))
        _ = work.next(first, lists: [])
        #expect(work.placeOfNext(lists: []) == .category(second))
        _ = work.next(second, lists: [])
        #expect(work.placeOfNext(lists: []) == .puzzle)
    }

    // MARK: The question about values the page doesn't name

    @Test func theQuestionUsesThePagesOwnWords() {
        let values = ["Left", "Right", "Right", "Left"]
        #expect(ImportQuestionWording.title(values: values) == "What are Left and Right?")
        #expect(ImportQuestionWording.leaveOutTitle(values: values) == "Don’t Keep Left and Right")
        #expect(ImportQuestionWording.title(values: ["Tall"]) == "What is Tall?")
        #expect(ImportQuestionWording.listed(["A", "B", "C"]) == "A, B and C")
        #expect(ImportQuestionWording.listed(["A", "B", "a", "C", "D"]) == "A, B, C and others", "three of them, each once")
    }

    @Test func theExampleIsFixedAndNeverAGuessAtTheAnswer() {
        #expect(ImportQuestionWording.detail(category: "People", values: ["Left", "Right"])
            == "The page says this about each person, but not what it is. Give it a name, such as Hair or Job.")
        #expect(ImportQuestionWording.detail(category: "Places", values: ["Left", "Right"])
            == "The page says this about each item, but not what it is. Give it a name, such as Color or Size.")
        // Words that could be hair would make "Hair" look like the app's answer.
        #expect(ImportQuestionWording.example(category: "People", values: ["Red", "Grey"]) == "Town or Hobby")
        #expect(ImportQuestionWording.example(category: "Places", values: ["Small", "Large"]) == "Maker or Price")
    }

    @Test func theItemsAreSaidToBeKeptEitherWay() {
        #expect(ImportQuestionWording.keptEitherWay(category: "People", count: 4) == "The four people are kept either way.")
        #expect(ImportQuestionWording.keptEitherWay(category: "Places", count: 3) == "The three items are kept either way.")
        #expect(ImportQuestionWording.keptEitherWay(category: "People", count: 1) == "The person is kept either way.")
        #expect(ImportQuestionWording.keptEitherWay(category: "Things", count: 12) == "The 12 items are kept either way.")
    }
}
