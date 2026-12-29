// Tests the rules of a puzzle put together from photos: the number of items,
// ticks, leaving out, differences from the series, and what stops saving.

import Foundation
import Testing
@testable import PencilMarks

struct GuidedImportTests {
    // MARK: Numbers and ticks

    @Test func theFirstCategorySetsTheNumberAndTheNextMustMatch() throws {
        var work = GuidedImport()
        let people = Guided.check(Guided.read("People", Guided.people), in: &work)
        #expect(work.itemCount == nil, "nothing is in the puzzle yet")
        #expect(work.next(people, lists: []) == .added)
        #expect(work.itemCount == 4)

        let places = Guided.check(Guided.read("Places", Guided.places + ["Shed"]), in: &work)
        #expect(work.countProblem(for: places) == .tooMany(1))
        #expect(work.next(places, lists: []) == .refused("5 ticked, and the others have 4. Untick the one that isn't in this puzzle."))
        let category = try #require(work.category(places))
        #expect(category.tickedCount == 5, "the app unticks nothing to make it fit")
        #expect(!category.isIn)

        work.edit(places) { $0.setTicked(false, Guided.id(of: "Shed", in: category)) }
        #expect(work.next(places, lists: []) == .added)
        #expect(work.inPuzzle.map(\.tickedNames) == [Guided.people, Guided.places])
    }

    @Test func tooFewSaysHowManyMore() {
        var work = GuidedImport()
        _ = work.next(Guided.check(Guided.read("People", Guided.people), in: &work), lists: [])
        let short = Guided.check(Guided.read("Places", ["Attic", "Garden"]), in: &work)
        #expect(work.countProblem(for: short) == .tooFew(2))
        #expect(work.problem(with: short) == "2 ticked, and the others have 4. 2 more are needed.")
        #expect(GuidedCountProblem.tooFew(1).rowText == "1 more needed")
    }

    @Test func aFirstCategoryNeedsThreeToEightItems() {
        var work = GuidedImport()
        let two = Guided.check(Guided.read("People", ["Ada", "Ben"]), in: &work)
        #expect(work.next(two, lists: []) == .refused("2 ticked. A category has 3 to 8 items."))
        let nine = Guided.check(Guided.read("Places", (1...9).map { "Room \($0)" }), in: &work)
        #expect(work.countProblem(for: nine) == .tooMany(1))
    }

    @Test func theOnlyCategoryInThePuzzleSaysHowManyItemsThereAre() throws {
        var work = GuidedImport()
        let people = Guided.check(Guided.read("People", Guided.people + ["Eve"]), in: &work)
        _ = work.next(people, lists: [])
        #expect(work.itemCount == 5)
        let category = try #require(work.category(people))
        work.edit(people) { $0.setTicked(false, Guided.id(of: "Eve", in: category)) }
        #expect(work.itemCount == 4)
        #expect(work.countProblem(for: people) == nil)
        work.remove(people)
        #expect(work.itemCount == nil)
    }

    @Test func useFiveOfEverythingChangesTheNumberAndGoesBack() {
        var work = GuidedImport()
        for (name, items) in [("People", Guided.people), ("Places", Guided.places)] {
            _ = work.next(Guided.check(Guided.read(name, items), in: &work), lists: [])
        }
        let things = Guided.check(Guided.read("Things", Guided.things + ["Pen"]), in: &work)
        #expect(work.countToUse(from: things) == 5)
        work.useCount(from: things)
        #expect(work.itemCount == 5)
        #expect(work.next(things, lists: []) == .added)
        #expect(work.inPuzzle.map { work.countProblem(for: $0.id) } == [.tooFew(1), .tooFew(1), nil])
        #expect(work.inPuzzle.map(\.tickedCount) == [4, 4, 5], "no item was ticked for the person")
        #expect(work.blocks(lists: []).contains { $0.text == "2 categories need 1 more item each." })
        #expect(work.nextStep(lists: []) == .fix(work.inPuzzle[0].id))

        work.useCountBefore()
        #expect(work.itemCount == 4)
        #expect(work.countBefore == nil)
        #expect(work.inPuzzle.map { work.countProblem(for: $0.id) } == [nil, nil, .tooMany(1)])
    }

    @Test func aCategoryIsInThePuzzleOnlyThroughNext() throws {
        var work = GuidedImport()
        let people = Guided.check(Guided.read("People", ["Ada"]), in: &work)
        work.edit(people) { $0.isIn = true }
        #expect(work.inPuzzle.isEmpty)
    }

    @Test func twoCategoriesOfOnePuzzleCantShareAName() {
        var work = GuidedImport()
        _ = work.next(Guided.check(Guided.read("People", Guided.people), in: &work), lists: [])
        let again = Guided.check(Guided.read(" people ", ["Eve", "Fay", "Gus", "Hal"]), in: &work)
        #expect(work.problem(with: again) == "people is already category 1 of this puzzle.")
    }

    @Test func aSeventhCategoryIsRefused() {
        var work = GuidedImport()
        for number in 1...6 {
            _ = work.next(Guided.check(Guided.read("Kind \(number)", (1...3).map { "Item \(number) \($0)" }), in: &work), lists: [])
        }
        let seventh = Guided.check(Guided.read("Kind 7", ["A", "B", "C"]), in: &work)
        #expect(work.next(seventh, lists: []) == .refused("A puzzle can have 6 categories."))
        #expect(work.nextStep(lists: []) == .check(seventh))
    }

    // MARK: Leaving out

    @Test func aLeftOutItemKeepsItsRowAndIsInNothing() throws {
        var work = GuidedImport()
        let id = Guided.check(Guided.read("People", Guided.people + ["Eve"], hair: ["Red", "Grey", "Fair", "Dark", "Blue"]), in: &work)
        let eve = Guided.id(of: "Eve", in: try #require(work.category(id)))
        work.edit(id) { $0.leaveOut(eve) }
        var category = try #require(work.category(id))
        #expect(category.found.items.map(\.name) == Guided.people + ["Eve"], "the row stays, so nothing moves")
        #expect(category.leftOut == [eve])
        #expect(category.tickedNames == Guided.people)
        #expect(category.kept.items.map(\.name) == Guided.people)

        work.edit(id) { $0.setTicked(true, eve) }
        #expect(work.category(id)?.tickedCount == 4, "it can't be ticked while it is left out")
        work.edit(id) { $0.putBack(eve) }
        category = try #require(work.category(id))
        #expect(category.kept.items.map(\.name) == Guided.people + ["Eve"])
        #expect(category.tickedCount == 4, "put back, it is in the series only")
    }

    @Test func leaveOutIsOfferedOnlyForAnUntickedItemReadHere() throws {
        let read = GuidedCategory(read: Guided.read("People", Guided.people))
        var category = read
        let ada = Guided.id(of: "Ada", in: category)
        #expect(!category.canLeaveOut(ada))
        category.setTicked(false, ada)
        #expect(category.canLeaveOut(ada))

        var saved = GuidedCategory(saved: SeriesList(name: "People", items: Guided.people))
        let listed = Guided.id(of: "Ada", in: saved)
        #expect(!saved.canLeaveOut(listed), "the series has it already")
        saved.leaveOut(listed)
        #expect(saved.leftOut.isEmpty)
    }

    @Test func leavingOutAnItemTakesItsQuestionsAndKeepsThePlace() throws {
        var found = Guided.read("People", Guided.people)
        found.questions = found.items.map { .init(subject: .item($0.id), printed: $0.name) }
        var category = GuidedCategory(read: found)
        category.answered = 2
        category.leaveOut(.item(found.items[0].id))
        #expect(category.found.questions.count == 3)
        #expect(category.answered == 1)
        #expect(category.openQuestion?.subject == .item(found.items[2].id), "the same question is still the open one")
    }

    // MARK: A category of the series

    @Test func anUntickedItemListedFromTheSeriesIsNotSentBack() {
        var category = GuidedCategory(saved: SeriesList(name: "People", items: Guided.people + ["Eve", "Fay"]), ticking: Guided.people)
        #expect(category.tickedNames == Guided.people)
        #expect(category.kept.items.map(\.name) == Guided.people)
        category.addItem(named: "Gus")
        #expect(category.kept.items.map(\.name) == Guided.people + ["Gus"], "a typed name is new, and ticked")
        #expect(category.addItem(named: " gus ") == nil)
    }

    @Test func useAllNeedsExactlyThePuzzlesNumberAndAddsOnce() throws {
        var work = GuidedImport()
        let people = SeriesList(name: "People", items: Guided.people)
        let many = SeriesList(name: "Rooms", items: (1...9).map { "Room \($0)" })
        let five = SeriesList(name: "Things", items: Guided.things + ["Pen"])
        #expect(work.canUseAll(people) && work.canUseAll(five))
        #expect(!work.canUseAll(many), "more than a puzzle can have")
        let used = work.use(people.items, of: people)
        let id = try #require(used)
        #expect(work.category(id)?.isIn == true)
        #expect(work.itemCount == 4)
        #expect(work.use(people.items, of: people) == nil, "a second tap adds nothing")
        #expect(work.categories.count == 1)
        #expect(!work.canUseAll(five), "the puzzle has 4 in each now")
    }

    // MARK: Differences

    @Test func nothingIsChosenUntilThePersonChooses() throws {
        var saved = SeriesList(name: "People", items: ["Ada", "Benn", "Cy", "Dot"])
        let hair = try saved.addProperty("Hair")
        try saved.setValue("Brown", of: hair.id, for: "Ada")
        var work = GuidedImport()
        let id = Guided.check(Guided.read("People", Guided.people, hair: ["Red", "", "", ""]), in: &work)
        #expect(work.next(id, lists: [saved]) == .differences)
        #expect(work.category(id)?.isIn == false)
        let differences = try #require(work.category(id)).differences(from: saved)
        #expect(differences.count == 2)
        #expect(differences.allSatisfy { $0.isOpen })
        #expect(work.category(id)?.plan(into: saved) == nil, "no plan while a difference is open")

        guard case .name(let name, _) = differences[0].kind, case .value(let value, _) = differences[1].kind else {
            Issue.record("a name and a value were expected")
            return
        }
        work.edit(id) { $0.choose(.keep, for: name) }
        #expect(work.next(id, lists: [saved]) == .differences, "one is still open")
        work.edit(id) { $0.choose(replaces: true, for: value) }
        #expect(work.next(id, lists: [saved]) == .added)
        let plan = try #require(work.category(id)?.plan(into: saved))
        #expect(work.category(id)?.puzzleItems(with: plan) == ["Ada", "Benn", "Cy", "Dot"], "kept: the puzzle uses the series' name")
    }

    @Test func eachChoiceGivesWhatItSays() throws {
        var saved = SeriesList(name: "People", items: ["Ada", "Benn"])
        let hair = try saved.addProperty("Hair")
        try saved.setValue("Brown", of: hair.id, for: "Ada")
        let category = GuidedCategory(read: Guided.read("People", ["Ada", "Ben", "Cy"], hair: ["Red", "", ""]))
        let differences = category.differences(from: saved)
        guard case .name(let name, _) = differences[0].kind, case .value(let value, _) = differences[1].kind else {
            Issue.record("a name and a value were expected")
            return
        }
        func result(_ choice: ItemConflict.Choice, replaces: Bool) throws -> (items: [String], hair: String?, puzzle: [String]) {
            var chosen = category
            chosen.choose(choice, for: name)
            chosen.choose(replaces: replaces, for: value)
            let plan = try #require(chosen.plan(into: saved))
            var list = saved
            try plan.apply(to: &list)
            return (list.items, list.value(of: hair.id, for: "Ada"), chosen.puzzleItems(with: plan))
        }
        var after = try result(.keep, replaces: false)
        #expect(after.items == ["Ada", "Benn", "Cy"] && after.hair == "Brown" && after.puzzle == ["Ada", "Benn", "Cy"])
        after = try result(.change, replaces: true)
        #expect(after.items == ["Ada", "Ben", "Cy"] && after.hair == "Red" && after.puzzle == ["Ada", "Ben", "Cy"])
        after = try result(.addBoth, replaces: false)
        #expect(after.items == ["Ada", "Benn", "Ben", "Cy"] && after.puzzle == ["Ada", "Ben", "Cy"])
    }

    @Test func theSameNameWithTheSameOrNoValueIsNoDifference() throws {
        var saved = SeriesList(name: "People", items: Guided.people)
        let hair = try saved.addProperty("Hair")
        try saved.setValue("Red", of: hair.id, for: "Ada")
        let category = GuidedCategory(read: Guided.read("People", Guided.people, hair: ["red", "Grey", "", ""]))
        #expect(category.differences(from: saved).isEmpty)
        #expect(category.plan(into: saved) != nil)
    }

    @Test func aValueOfAnItemAddedAsAnotherIsNoDifference() throws {
        var saved = SeriesList(name: "People", items: ["Benn"])
        let hair = try saved.addProperty("Hair")
        try saved.setValue("Brown", of: hair.id, for: "Benn")
        var category = GuidedCategory(read: Guided.read("People", ["Ben"], hair: ["Red"]))
        #expect(category.differences(from: saved).count == 2)
        guard case .name(let name, _) = category.differences(from: saved)[0].kind else { return }
        category.choose(.addBoth, for: name)
        #expect(category.differences(from: saved).count == 1)
        #expect(!category.hasOpenDifferences(from: saved))
    }

    @Test func aDifferenceTheSeriesGainsSinceIsANewOne() throws {
        var saved = SeriesList(name: "People", items: ["Ada"])
        let hair = try saved.addProperty("Hair")
        try saved.setValue("Brown", of: hair.id, for: "Ada")
        var category = GuidedCategory(read: Guided.read("People", ["Ada"], hair: ["Red"]))
        guard case .value(let value, _) = category.differences(from: saved)[0].kind else { return }
        category.choose(replaces: false, for: value)
        #expect(!category.hasOpenDifferences(from: saved))
        try saved.setValue("Black", of: hair.id, for: "Ada")
        #expect(category.hasOpenDifferences(from: saved), "the choice was about Brown")
    }

    // MARK: Ready, and what comes next

    @Test func whatStopsSavingIsSaidInTheOrderToFixIt() {
        var work = GuidedImport()
        #expect(work.blocks(lists: []).map(\.kind) == [.tooFewCategories, .cluesUndecided, .noName])
        #expect(work.nextStep(lists: []) == .photo(category: 1))
        for (name, items) in [("People", Guided.people), ("Places", Guided.places), ("Things", Guided.things)] {
            _ = work.next(Guided.check(Guided.read(name, items), in: &work), lists: [])
        }
        #expect(work.categoryAskedFor == 4)
        #expect(work.nextStep(lists: []) == .photo(category: 4), "more may come until the person goes to the clues")
        work.goToClues()
        #expect(work.categoryAskedFor == nil)
        #expect(work.nextStep(lists: []) == .clues)
        work.skipClues()
        #expect(work.blocks(lists: []).map(\.text) == ["Type a name for the puzzle to save it."])
        work.typeName("Supper")
        #expect(work.blocks(lists: []).isEmpty)
        #expect(work.nextStep(lists: []) == .statements)
        work.skipStatements()
        #expect(work.nextStep(lists: []) == .save)
        #expect(work.summary == "3 categories, 4 items each, no clues yet")

        work.waiting = [GuidedPhoto(purpose: .category)]
        #expect(work.blocks(lists: []).map(\.kind) == [.photosWaiting])
        #expect(!work.canGoToClues)
    }

    @Test func cluesAndStatementsCanComeBeforeTheCategoriesAreDone() {
        var work = GuidedImport()
        #expect(!work.canGoToClues, "a category comes first")
        let people = Guided.check(Guided.read("People", Guided.people), in: &work)
        #expect(work.nextStep(lists: []) == .check(people) && work.canGoToClues)
        work.goToClues()
        #expect(work.nextStep(lists: []) == .clues)
        work.takeClues("1. Ada was in the Attic today.")
        work.useClues()
        #expect(work.nextStep(lists: []) == .statements)
        let photo = GuidedPhoto(purpose: .statements)
        #expect(work.take(GuidedRead(text: "Ada: I like tea.\nBen: I never had the Rope."), for: photo, lists: []) == .clues(count: 3))
        #expect(work.clues.texts.count { Clue.statementWords(of: $0) != nil } == 2)
        #expect(work.nextStep(lists: []) == .check(people), "what is left of the categories comes back")
        #expect(work.next(people, lists: []) == .added)
        #expect(work.nextStep(lists: []) == .photo(category: 2) && work.blocks(lists: []).first?.kind == .tooFewCategories)
    }

    @Test func aPageOfStatementsIsStatementsWithoutAHeadingAndAlsoWithoutClues() {
        var clues = GuidedClues()
        clues.state = .skipped
        clues.takeStatements("I was in the Attic all day.\nI never saw the Rope there.")
        #expect(clues.texts.count == 2 && clues.texts.allSatisfy { Clue.statementWords(of: $0) != nil })
        #expect(clues.isStatementsDecided)
        var typed = GuidedClues()
        typed.addStatementsHeading()
        typed.addStatementsHeading()
        #expect(typed.text == "STATEMENTS\n" && typed.texts.isEmpty && !typed.isStatementsDecided)
    }

    @Test func skippingTheRestKeepsWhatWasReadAndLeavesTheOthersBlank() throws {
        var found = Guided.read("People", Guided.people, hair: ["Red", "", "Grey?", ""])
        let hair = found.columns[0].id, other = CategoryImport.Column(name: "")
        found.columns.append(other)
        found.items[0].values[other.id] = "Left"
        found.items[3].name = ""
        found.questions = [.init(subject: .value(found.items[1].id, hair)), .init(subject: .column(other.id)),
                           .init(subject: .value(found.items[2].id, hair)), .init(subject: .item(found.items[3].id)),
                           .init(subject: .value(found.items[3].id, hair))]
        #expect(found.canSkipQuestions(from: 0) && !found.canSkipQuestions(from: 4))
        var work = GuidedImport()
        let id = Guided.check(found, in: &work)
        work.edit(id) { $0.skipQuestions(lists: []) }
        let category = try #require(work.category(id))
        #expect(category.found.questions.map(\.subject) == [.item(found.items[3].id)], "a name nobody could read is still asked for")
        #expect(category.found.items.map { $0.values[hair] } == ["Red", "", "Grey?", ""] && category.found.columns[1].name == "Value 1")
        #expect(!category.found.canSkipQuestions(from: 0))

        work.edit(id) {
            $0.setText("Dot", for: .item(found.items[3].id))
            $0.answered += 1
        }
        #expect(work.next(id, lists: []) == .added, "blank values stop nothing")
        var list = SeriesList(name: "People")
        try #require(work.category(id)?.plan(into: list)).apply(to: &list)
        let property = try #require(list.properties.first { $0.name == "Hair" })
        #expect(list.items.map { list.value(of: property.id, for: $0) } == ["Red", nil, "Grey?", nil])
    }

    @Test func theMessageSaysWhereAnUntickedItemGoes() throws {
        var work = GuidedImport()
        let id = Guided.check(Guided.read("People", Guided.people + ["Eve"]), in: &work)
        #expect(work.message(for: id, series: "Manor").text == "Next adds these 5 to the puzzle.")
        let category = try #require(work.category(id))
        work.edit(id) { $0.setTicked(false, Guided.id(of: "Eve", in: category)) }
        #expect(work.message(for: id, series: "Manor").text == "4 ticked. Eve is saved in Manor only. Leave Out keeps it out of Manor too.")
    }

    // MARK: The name

    @Test func theNameComesFromTheCluePageButNeverOverATypedOne() {
        var work = GuidedImport()
        work.takeClues("The Late Supper\n1. Ada was in the Attic today.\n2. Ben never had the Rope.")
        #expect(work.name == "The Late Supper")
        #expect(work.clues.texts.count == 2)
        work.typeName("My Own")
        work.takeClues("Another Title\n1. Cy had the Lamp all day.\n2. Dot was not in the Hall.", replacing: true)
        #expect(work.name == "My Own")

        var plain = GuidedImport()
        plain.takeClues("1. Ada was in the Attic today.\n2. Ben never had the Rope.")
        #expect(plain.name.isEmpty, "a name is never made up")
        #expect(plain.blocks(lists: []).contains { $0.kind == .noName })
    }
}
