// Tests the message and the three buttons at the bottom of each page of the
// guided photo import, state by state, as the approved screens show them.

import Foundation
import Testing
@testable import PencilMarks

struct GuidedDockTests {
    private static let six = [("People", Guided.people), ("Places", Guided.places), ("Things", Guided.things),
                              ("Suppers", ["Pie", "Soup", "Stew", "Cake"]), ("Days", ["Mon", "Tue", "Wed", "Thu"]), ("Pets", ["Cat", "Dog", "Hen", "Owl"])]
    private static let clueText = "1. Ada was in the Attic today.\n2. Ben never had the Rope."

    /// A puzzle with this many categories in it, four items each, and nothing else.
    private func puzzle(_ count: Int) -> GuidedImport {
        var work = GuidedImport()
        for (name, items) in Self.six.prefix(count) { _ = work.next(Guided.check(Guided.read(name, items), in: &work), lists: []) }
        return work
    }

    private func facts(_ work: GuidedImport, lists: [SeriesList] = [], cameraOff: String? = nil,
                       readProblem: GuidedPhotoPurpose? = nil, saved: String? = nil) -> GuidedFacts {
        GuidedFacts(work: work, lists: lists, series: "Manor", cameraOff: cameraOff, readProblem: readProblem, saved: saved)
    }

    private func titles(_ dock: GuidedDock) -> [String] { [dock.main.title, dock.first.title, dock.second.title] }
    private func isOn(_ dock: GuidedDock) -> [Bool] { [dock.main.isOn, dock.first.isOn, dock.second.isOn] }

    // MARK: The puzzle page

    @Test func anEmptyPuzzleAsksForCategoryOne() {
        let dock = GuidedDock.make(for: .puzzle, facts(GuidedImport()))
        #expect(dock.message == "Next: category 1" && !dock.isProblem)
        #expect(titles(dock) == ["Take Photo of Category 1", "Choose Photo", "Type It"], "with nothing saved, Use Saved is Type It")
        #expect(isOn(dock) == [true, true, true])
        #expect(dock.main.action == .camera(.category) && dock.first.action == .choosePhoto(.category) && dock.second.action == .useSaved)
        let withSaved = GuidedDock.make(for: .puzzle, facts(GuidedImport(), lists: [SeriesList(name: "People", items: Guided.people)]))
        #expect(withSaved.second.title == "Use Saved")
    }

    @Test func rightAfterSaveAndNextPuzzleTheMessageSaysWhatWasSaved() {
        let saved = "Supper was saved in Manor. This is a new puzzle."
        #expect(GuidedDock.make(for: .puzzle, facts(GuidedImport(), saved: saved)).message == saved)
        var started = GuidedImport()
        started.typeName("Tea")
        #expect(GuidedDock.make(for: .puzzle, facts(started, saved: saved)).message == "Next: category 1", "only until something is done")
    }

    @Test func aRefusedCameraDimsTakePhotoAndSaysWhy() {
        let dock = GuidedDock.make(for: .puzzle, facts(GuidedImport(), cameraOff: "The camera is off for Pencil Marks."))
        #expect(isOn(dock) == [false, true, true], "the button stays, dimmed; photos can still be chosen")
        #expect(dock.main.title == "Take Photo of Category 1" && dock.main.reason == "The camera is off for Pencil Marks.")
    }

    @Test func whileAPhotoIsReadTheMainButtonIsStopAndTheOthersAreDimmed() {
        var work = GuidedImport()
        work.waiting = [GuidedPhoto(purpose: .category)]
        var dock = GuidedDock.make(for: .puzzle, facts(work))
        #expect(dock.message == "Reading the photo" && titles(dock) == ["Stop", "Choose Photo", "Type It"])
        #expect(isOn(dock) == [true, false, false] && dock.main.action == .stop)
        work.waiting.append(GuidedPhoto(purpose: .category, isAlone: false))
        dock = GuidedDock.make(for: .puzzle, facts(work))
        #expect(dock.message == "Reading 2 photos")
    }

    @Test func afterAPhotoWithNoWordsTheSameStepIsOfferedAgain() {
        let dock = GuidedDock.make(for: .puzzle, facts(puzzle(1), readProblem: .category))
        #expect(dock.message == "Next: category 2" && titles(dock) == ["Take Photo Again", "Choose Photo", "Type It"])
        let clues = GuidedDock.make(for: .puzzle, facts(puzzle(3), readProblem: .clues))
        #expect(clues.message == "Next: the clues" && clues.second.title == "Type Them" && clues.main.action == .camera(.clues))
    }

    @Test func fromTheThirdCategoryItSaysTheCluesCanCome() {
        #expect(GuidedDock.make(for: .puzzle, facts(puzzle(2))).message == "Next: category 3")
        let dock = GuidedDock.make(for: .puzzle, facts(puzzle(3)))
        #expect(dock.message == "Take or choose category 4, or go to the clues." && dock.main.title == "Take Photo of Category 4")
    }

    @Test func afterGoToCluesTheCluesAreAskedFor() {
        var work = puzzle(3)
        work.goToClues()
        var dock = GuidedDock.make(for: .puzzle, facts(work))
        #expect(dock.message == "Next: the clues" && titles(dock) == ["Take Photo of the Clues", "Choose Photo", "Type Them"])
        #expect(dock.main.action == .camera(.clues) && dock.first.action == .choosePhoto(.clues) && dock.second.action == .open(.cluesText))
        // Clues that were read among the category photos wait for this step.
        work.takeClues(Self.clueText)
        dock = GuidedDock.make(for: .puzzle, facts(work))
        #expect(dock.message == "2 clues found" && dock.main.title == "Check the 2 Clues" && dock.main.action == .open(.clues))
    }

    @Test func aCategoryThatWaitsToBeCheckedComesFirst() {
        var work = puzzle(1)
        let id = Guided.check(Guided.read("Places", Guided.places), in: &work)
        let dock = GuidedDock.make(for: .puzzle, facts(work))
        #expect(dock.message == "Places is not in the puzzle yet." && dock.main.title == "Check Places")
        #expect(dock.main.action == .open(.category(id)) && isOn(dock) == [true, false, true] && dock.second.action == .goToClues)
    }

    @Test func theStatementsComeAfterTheClues() {
        var work = puzzle(1)
        work.skipClues()
        var dock = GuidedDock.make(for: .puzzle, facts(work))
        #expect(dock.message == "Next: the statements" && titles(dock) == ["Take Photo of the Statements", "Choose Photo", "Type Them"])
        #expect(dock.main.action == .camera(.statements) && dock.first.action == .choosePhoto(.statements) && dock.second.action == .typeStatements)
        work.skipStatements()
        dock = GuidedDock.make(for: .puzzle, facts(work))
        #expect(dock.message == "Next: category 2" && dock.main.title == "Take Photo of Category 2")
    }

    @Test func aWrongNumberOffersTheFixAndTheWayBack() throws {
        var work = puzzle(3)
        let id = Guided.check(Guided.read("Suppers", ["Pie", "Soup", "Stew", "Cake", "Loaf"]), in: &work)
        work.useCount(from: id)
        #expect(work.next(id, lists: []) == .added)
        let people = try #require(work.inPuzzle.first)
        let dock = GuidedDock.make(for: .puzzle, facts(work))
        #expect(dock.message == "3 categories need 1 more item each." && dock.isProblem)
        #expect(titles(dock) == ["Fix People", "Back to 4 Each", "Go to Clues"] && isOn(dock) == [true, true, true])
        #expect(dock.main.action == .open(.category(people.id)) && dock.first.action == .useCountBefore && dock.second.action == .goToClues)
    }

    @Test func saveWaitsForANameAndSaysSo() {
        var work = Guided.ready()
        var dock = GuidedDock.make(for: .puzzle, facts(work))
        #expect(dock.message == "3 categories, 4 items each, 2 clues" && !dock.isProblem)
        #expect(titles(dock) == ["Save and Open", "Add Category", "Save and Next Puzzle"] && isOn(dock) == [true, true, true])
        #expect(dock.main.action == .save(opens: true) && dock.first.action == .open(.saved) && dock.second.action == .save(opens: false))
        work.typeName("")
        dock = GuidedDock.make(for: .puzzle, facts(work))
        #expect(dock.message == "Type a name for the puzzle to save it." && dock.isProblem)
        #expect(isOn(dock) == [false, true, false] && dock.main.reason == dock.message, "dimmed, with the reason, and still there")
    }

    @Test func aNameLeftInAClueIsSaidAndNeverStopsSaving() throws {
        var work = Guided.ready(clues: Self.clueText)
        let places = try #require(work.inPuzzle.first { $0.name == "Places" })
        work.edit(places.id) { $0.changeItem(Guided.id(of: "Attic", in: places), name: "Loft") }
        let dock = GuidedDock.make(for: .puzzle, facts(work))
        #expect(dock.message == "Clue 1 still says Attic. The rest is as it was." && !dock.isProblem && dock.main.isOn)
        let clues = GuidedDock.make(for: .clues, facts(work))
        #expect(clues.message == "Clue 1 says Attic, which isn’t in the puzzle now." && clues.main.isOn)
    }

    // MARK: A category's page

    @Test func nextCategoryIsTheMainButtonUntilTheSixthAndCluesWorkFromTheFirst() {
        var work = puzzle(0)
        var id = Guided.check(Guided.read("People", Guided.people), in: &work)
        var dock = GuidedDock.make(for: .category(id), facts(work))
        #expect(dock.message == "Next adds these 4 to the puzzle.")
        #expect(titles(dock) == ["Next Category", "Next from Saved", "Go to Clues"] && isOn(dock) == [true, true, true])
        #expect(dock.main.action == .next(id, then: .camera) && dock.first.action == .next(id, then: .saved))
        #expect(dock.second.action == .next(id, then: .clues))

        work = puzzle(2)
        id = Guided.check(Guided.read("Things", Guided.things), in: &work)
        dock = GuidedDock.make(for: .category(id), facts(work))
        #expect(isOn(dock) == [true, true, true] && dock.second.action == .next(id, then: .clues))

        work = puzzle(5)
        id = Guided.check(Guided.read("Pets", ["Cat", "Dog", "Hen", "Owl"]), in: &work)
        dock = GuidedDock.make(for: .category(id), facts(work))
        #expect(titles(dock) == ["Go to Clues", "Next from Saved", "Next Category"] && isOn(dock) == [true, false, false], "after the sixth only the clues are left")
    }

    @Test func tooManyOrTooFewItemsLeaveOnlyTheCluesAndSayHowMany() {
        var work = puzzle(3)
        let five = Guided.check(Guided.read("Suppers", ["Pie", "Soup", "Stew", "Cake", "Loaf"]), in: &work)
        var dock = GuidedDock.make(for: .category(five), facts(work))
        #expect(dock.message == "5 ticked, and the others have 4. Untick the one that isn't in this puzzle." && dock.isProblem)
        #expect(isOn(dock) == [false, false, true] && titles(dock) == ["Next Category", "Next from Saved", "Go to Clues"])
        #expect(dock.second.action == .goToClues, "the category stays to be checked")
        work.remove(five)
        let three = Guided.check(Guided.read("Suppers", ["Pie", "Soup", "Stew"]), in: &work)
        dock = GuidedDock.make(for: .category(three), facts(work))
        #expect(dock.message == "3 ticked, and the others have 4. One more is needed." && isOn(dock) == [false, false, true])
    }

    @Test func whilePhotosWaitTheMainButtonIsNextPhotoAndTheOthersAreDimmed() {
        var work = GuidedImport()
        let id = Guided.check(Guided.read("People", Guided.people), in: &work)
        work.waiting = [GuidedPhoto(purpose: .category, isAlone: false)]
        let dock = GuidedDock.make(for: .category(id), facts(work))
        #expect(titles(dock) == ["Next Photo", "Next from Saved", "Go to Clues"] && isOn(dock) == [true, false, false])
        #expect(dock.main.action == .next(id, then: .nextPhoto))
    }

    @Test func photoAgainShowsStopOnThatCategorysPage() {
        var work = GuidedImport()
        let id = Guided.check(Guided.read("People", Guided.people), in: &work)
        work.waiting = [GuidedPhoto(purpose: .again(id))]
        let dock = GuidedDock.make(for: .category(id), facts(work))
        #expect(dock.message == "Reading the photo" && dock.main.title == "Stop" && isOn(dock) == [true, false, false])
    }

    @Test func aCategoryOfTheSeriesHasAddUntickAllAndNewName() {
        var work = puzzle(1)
        let list = SeriesList(name: "Places", items: Guided.places + ["Barn", "Shed"])
        let category = GuidedCategory(saved: list)
        work.add(category)
        var dock = GuidedDock.make(for: .category(category.id), facts(work, lists: [list]))
        #expect(titles(dock) == ["Add", "Untick All", "New Name"] && isOn(dock) == [false, false, true])
        work.edit(category.id) { $0.tickOnly(["Attic", "Garden", "Cellar"]) }
        dock = GuidedDock.make(for: .category(category.id), facts(work, lists: [list]))
        #expect(dock.message == "3 ticked, 1 more needed" && isOn(dock) == [false, true, true])
        work.edit(category.id) { $0.tickOnly(Guided.places) }
        dock = GuidedDock.make(for: .category(category.id), facts(work, lists: [list]))
        #expect(dock.message == "Add puts these 4 in the puzzle." && isOn(dock) == [true, true, true])
        #expect(dock.main.action == .next(category.id, then: .saved), "and back to the list it was chosen from")
    }

    @Test func aCategoryInThePuzzleHasDoneAndSaysTheRestStays() throws {
        let work = puzzle(3)
        let id = try #require(work.inPuzzle.last?.id)
        let dock = GuidedDock.make(for: .category(id), facts(work))
        #expect(dock.message == "Your other categories and the clues stay as they are.")
        #expect(titles(dock) == ["Done", "Choose Photo", "Use Saved"] && dock.main.action == .open(.puzzle))
        #expect(dock.first.action == .choosePhoto(.again(id)) && dock.second.action == .open(.saved))
    }

    // MARK: Differences

    @Test func differencesDimAllButTheCluesUntilEachHasAChoice() throws {
        let list = SeriesList(name: "People", items: ["Ada", "Benjamin", "Cy", "Dot"])
        var work = GuidedImport()
        let id = Guided.check(Guided.read("People", ["Ada", "Benjamim", "Cy", "Dot"]), in: &work)
        #expect(work.next(id, lists: [list]) == .differences)
        var dock = GuidedDock.make(for: .differences(id), facts(work, lists: [list]))
        #expect(dock.message == "Choose one for the difference." && !dock.isProblem)
        #expect(titles(dock) == ["Next Category", "Next from Saved", "Go to Clues"] && isOn(dock) == [false, false, true])
        let difference = try #require(work.category(id)?.differences(from: list).first)
        guard case .name(let conflict, let chosen) = difference.kind else {
            Issue.record("a name was expected to differ")
            return
        }
        #expect(chosen == nil, "nothing is chosen for the person")
        work.edit(id) { $0.choose(.keep, for: conflict) }
        dock = GuidedDock.make(for: .differences(id), facts(work, lists: [list]))
        #expect(dock.main.isOn && dock.first.isOn)
        #expect(work.next(id, lists: [list]) == .added)
    }

    @Test func twoPageNamesKeptAsOneItemAreAProblemThePersonSees() throws {
        let list = SeriesList(name: "People", items: ["Benjamin", "Ada", "Cy"])
        var work = GuidedImport()
        let id = Guided.check(Guided.read("People", ["Benjamim", "Benjamyn", "Ada", "Cy"]), in: &work)
        let conflicts = try #require(work.category(id)).differences(from: list).compactMap { difference -> ItemConflict? in
            if case .name(let conflict, _) = difference.kind { conflict } else { nil }
        }
        #expect(conflicts.map(\.existing) == ["Benjamin", "Benjamin"])
        work.edit(id) { category in conflicts.forEach { category.choose(.keep, for: $0) } }
        let said = "Benjamim and Benjamyn can't both be Benjamin. Choose something else for one of them."
        #expect(work.category(id)?.sharedItemProblem(in: list) == said)
        #expect(work.next(id, lists: [list]) == .differences, "it opens where the choices are, and nothing is added")
        #expect(work.category(id)?.isIn == false)
        let dock = GuidedDock.make(for: .differences(id), facts(work, lists: [list]))
        #expect(dock.message == said && dock.isProblem && isOn(dock) == [false, false, true])

        work.edit(id) { $0.choose(.addBoth, for: conflicts[1]) }
        #expect(work.category(id)?.sharedItemProblem(in: list) == nil)
        #expect(work.next(id, lists: [list]) == .added)
    }

    @Test func aSeriesThatChangedSinceStopsSavingAtTheDifferences() throws {
        var work = GuidedImport()
        let id = Guided.check(Guided.read("People", ["Benjamim", "Benjamyn", "Cy", "Dot"]), in: &work)
        for (name, items) in Self.six[1...2] { _ = work.next(Guided.check(Guided.read(name, items), in: &work), lists: []) }
        #expect(work.next(id, lists: []) == .added)
        work.typeName("Supper")
        work.skipClues()
        work.skipStatements()
        #expect(work.blocks(lists: []).isEmpty)
        // Another device adds Benjamin to the series meanwhile.
        let list = SeriesList(name: "People", items: ["Benjamin"])
        var dock = GuidedDock.make(for: .puzzle, facts(work, lists: [list]))
        #expect(dock.message == "Choose one for each of the 2 differences in People." && dock.isProblem)
        #expect(dock.main.title == "Check Differences" && dock.main.action == .open(.differences(id)) && !dock.second.isOn)
        let conflicts = try #require(work.category(id)).differences(from: list).compactMap { difference -> ItemConflict? in
            if case .name(let conflict, _) = difference.kind { conflict } else { nil }
        }
        work.edit(id) { category in conflicts.forEach { category.choose(.keep, for: $0) } }
        dock = GuidedDock.make(for: .puzzle, facts(work, lists: [list]))
        #expect(dock.message == "Benjamim and Benjamyn can't both be Benjamin. Choose something else for one of them.")
        #expect(dock.main.title == "Check Differences" && !dock.second.isOn, "two names as one item still stop saving")
        #expect(throws: GuidedSaveProblem.differences([id])) { try work.applied(to: PuzzleSeries(name: "Manor", lists: [list])) }
    }

    // MARK: Clues, the saved list, and pages that only tell

    @Test func theCluesPageUsesTheCluesOrAsksForThem() {
        var work = puzzle(3)
        work.goToClues()
        var dock = GuidedDock.make(for: .clues, facts(work))
        #expect(dock.message == "No clues yet. Take a photo of them, or type them.")
        #expect(titles(dock) == ["Use These Clues", "Edit as Text", "Take Photo"] && isOn(dock) == [false, true, true])
        work.takeClues(Self.clueText)
        dock = GuidedDock.make(for: .clues, facts(work))
        #expect(dock.message == "2 clues found" && titles(dock) == ["Use These 2 Clues", "Edit as Text", "Next Page"])
        #expect(dock.main.action == .useClues && dock.first.action == .open(.cluesText) && dock.second.action == .camera(.clues))
        work.waiting = [GuidedPhoto(purpose: .clues)]
        dock = GuidedDock.make(for: .clues, facts(work))
        #expect(dock.main.title == "Stop" && isOn(dock) == [true, false, false])
    }

    @Test func theSavedListSaysHowManyAreInAndOffersTheNextPhoto() {
        let lists = [SeriesList(name: "People", items: Guided.people)]
        var dock = GuidedDock.make(for: .saved, facts(puzzle(0), lists: lists))
        #expect(dock.message == "Tap a category to choose its items. Use All takes every one.")
        #expect(titles(dock) == ["Take Photo of Category 1", "Back to Puzzle", "Go to Clues"] && isOn(dock) == [true, true, false])
        #expect(dock.first.action == .open(.puzzle))
        dock = GuidedDock.make(for: .saved, facts(puzzle(3), lists: lists))
        #expect(dock.message == "3 categories are in the puzzle." && dock.main.title == "Take Photo of Category 4" && dock.second.isOn)
        dock = GuidedDock.make(for: .saved, facts(puzzle(6), lists: lists))
        #expect(!dock.main.isOn && dock.main.reason == "A puzzle can have 6 categories.")
    }

    @Test func aPageThatMayBeCluesAsksWhatItIs() {
        var work = puzzle(3)
        _ = work.take(GuidedRead(text: Self.clueText), for: GuidedPhoto(purpose: .category), lists: [])
        let page = work.unknownPages[0].id
        let dock = GuidedDock.make(for: .unknownPage(page), facts(work))
        #expect(dock.message == "What is this page?" && titles(dock) == ["Use It for the Clues", "It’s a Category", "Choose Photo"])
        #expect(dock.main.action == .useForClues(page) && dock.first.action == .useAsCategory(page))
        // On the puzzle page the same question comes before anything else.
        let puzzle = GuidedDock.make(for: .puzzle, facts(work))
        #expect(puzzle.main.action == .open(.unknownPage(page)) && isOn(puzzle) == [true, false, false])
    }

    @Test func whatCantBeReadOffersCloseStartOverAndTryAgain() {
        let dock = GuidedDock.unreadable
        #expect(dock.message == "Nothing is removed until you tap Start Over." && titles(dock) == ["Close", "Start Over", "Try Again"])
        #expect(dock.main.action == .close && dock.first.action == .startOver && dock.second.action == .tryAgain)
    }
}
