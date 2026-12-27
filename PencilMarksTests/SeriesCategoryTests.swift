// Tests choosing a series category for each set of labels in the setup
// form, adding names in the picker, and that one series' names never
// reach another series.

import Foundation
import SwiftData
import Testing
@testable import PencilMarks

struct SeriesCategoryTests {
    private let people = SeriesList(name: "People", items: ["Ada", "Ben"])
    private let places = SeriesList(name: "Places", items: ["Attic", "Barn"])

    private func manor() -> PuzzleSeries { PuzzleSeries(name: "Manor", lists: [people, places]) }

    /// The Series row with Manor chosen, the way the screen does it.
    private func row(others: [PuzzleSeries] = []) -> SetupSeries {
        let manor = manor()
        var row = SetupSeries(all: [manor] + others)
        row.choice = .existing(manor.id)
        _ = row.seriesLeft()
        return row
    }

    private func items(_ form: SetupForm, _ category: Int = 0) -> [String] {
        form.draft.categories[category].items
    }

    @Test func aCategoryStartsUnsetAndTakesTheChosenOnesName() {
        var row = row()
        var form = SetupForm(draft: .blank())
        #expect(row.offersCategories)
        #expect(row.categoryChoice(for: 0, in: form.draft) == .unset)
        #expect(!row.typesName(of: 0, in: form.draft))
        #expect(row.list(for: 0, in: form.draft) == nil)
        row.choose(.existing(people.id), for: 0, in: &form)
        #expect(form.categoryName(0) == "People")
        #expect(row.categoryChoice(for: 0, in: form.draft) == .existing(people.id))
        #expect(row.list(for: 0, in: form.draft) == people, "only that category's names are offered")
        #expect(row.usableLists(for: 1, in: form.draft) == [places], "a category is used once")
    }

    @Test func aNewCategoryIsTypedAndItsFieldStaysWhenItMatchesAnother() {
        var row = row()
        var form = SetupForm(draft: .blank())
        row.choose(.existing(people.id), for: 0, in: &form)
        form.setItemName("Ada", category: 0, item: 0)
        form.setItemName("Zed", category: 0, item: 1)
        row.choose(.new, for: 0, in: &form)
        #expect(form.categoryName(0).isEmpty)
        #expect(items(form) == ["", "Zed", "", ""], "People's names leave, a typed one stays")
        #expect(row.typesName(of: 0, in: form.draft))
        form.setCategoryName("Places", category: 0)
        #expect(row.typesName(of: 0, in: form.draft), "the field must not vanish while typing")
    }

    @Test func anImportedCategoryNameIsKeptAsANewOne() {
        let row = row()
        var form = SetupForm(draft: .blank())
        form.setCategoryName("Pets", category: 0)
        #expect(row.categoryChoice(for: 0, in: form.draft) == .new)
        form.setCategoryName(" people", category: 0)
        #expect(row.categoryChoice(for: 0, in: form.draft) == .existing(people.id))
    }

    @Test func withoutCategoriesToChooseTheNameIsTyped() {
        let form = SetupForm(draft: .blank())
        #expect(SetupSeries().typesName(of: 0, in: form.draft))
        let empty = PuzzleSeries(name: "Empty")
        var row = SetupSeries(all: [empty])
        row.choice = .existing(empty.id)
        #expect(!row.offersCategories)
        #expect(row.typesName(of: 0, in: form.draft))
    }

    @Test func returnSkipsTheNameOfACategoryChosenFromTheSeries() {
        var row = row()
        var form = SetupForm(draft: .blank())
        row.choose(.existing(people.id), for: 0, in: &form)
        #expect(row.next(after: .title, in: form) == .item(category: 0, item: 0))
        #expect(row.next(after: .item(category: 0, item: 3), in: form) == .item(category: 1, item: 0))
        row.choose(.new, for: 1, in: &form)
        #expect(row.next(after: .item(category: 0, item: 3), in: form) == .categoryName(1))
    }

    // MARK: Adding a name in the picker

    @Test func aNewNameIsTickedAndGoesInThePuzzle() {
        var form = SetupForm(draft: .blank())
        var picker = SeriesPicker(list: people, category: 0, in: form.draft)
        let problem1 = picker.add(" Zed ")
        #expect(problem1 == nil)
        #expect(picker.extras == ["Zed"])
        let problem2 = picker.add("zed")
        #expect(problem2 != nil, "already chosen")
        let problem3 = picker.add("ada")
        #expect(problem3 == nil)
        #expect(picker.chosenItems == ["Ada"], "a name the category has is ticked, not added twice")
        #expect(picker.extras == ["Zed"])
        let problem4 = picker.add("  ")
        #expect(problem4 != nil)
        picker.apply(to: &form, category: 0)
        #expect(items(form) == ["Ada", "Zed", "", ""])
    }

    @Test func aNewNameIsRefusedWhenEveryPlaceIsTaken() {
        var picker = SeriesPicker(list: people, category: 0, in: SetupForm(draft: .blank()).draft)
        for name in ["W", "X", "Y", "Z"] {
            let problem = picker.add(name)
            #expect(problem == nil)
        }
        let problem5 = picker.add("One more")
        #expect(problem5 != nil)
        #expect(picker.extras == ["W", "X", "Y", "Z"])
    }

    // MARK: Series kept apart

    @Test func movingToAnotherSeriesLeavesTheFirstOnesNamesBehind() throws {
        let farm = PuzzleSeries(name: "Farm", lists: [SeriesList(name: "people", items: ["Ben", "Cy"])])
        var row = row(others: [farm])
        var form = SetupForm(draft: .blank())
        row.choose(.existing(people.id), for: 0, in: &form)
        for (index, name) in ["Ada", "Ben", "Zed"].enumerated() { form.setItemName(name, category: 0, item: index) }
        row.choose(.existing(places.id), for: 1, in: &form)
        form.setItemName("Attic", category: 1, item: 0)
        // A category that is hidden again must not bring its names back.
        form.resize(categoryCount: 4, itemCount: 4)
        form.setItemName("Hidden", category: 3, item: 0)
        form.resize(categoryCount: 3, itemCount: 4)

        // Going through None is still leaving Manor.
        row.choice = .none
        let leftForNone = row.seriesLeft()
        #expect(leftForNone == nil)
        row.choice = .existing(farm.id)
        let leaving = row.seriesLeft()
        let left = try #require(leaving)
        #expect(left.name == "Manor")
        form.leave(left, for: row.selected)
        #expect(form.categoryName(0) == "people")
        #expect(items(form) == ["", "Ben", "Zed", ""], "Farm has Ben, Zed was typed, Ada is Manor's")
        #expect(form.categoryName(1).isEmpty)
        #expect(items(form, 1) == ["", "", "", ""])
        form.resize(categoryCount: 4, itemCount: 4)
        #expect(items(form, 3) == ["", "", "", ""])
    }

    @Test func movingToANewSeriesAlsoLeavesThemBehind() {
        var row = row()
        row.choice = .new
        let first = row.seriesLeft()
        let second = row.seriesLeft()
        #expect(first?.name == "Manor")
        #expect(second == nil, "left once")
    }

    @MainActor
    @Test func eachSeriesOffersAndKeepsOnlyItsOwnNames() throws {
        // Held for the whole test: a context does not keep its container.
        let container = try PuzzleStore.makeContainer(inMemory: true)
        let store = PuzzleStore(context: container.mainContext)
        let manor = try store.createSeries(named: "Manor", lists: [people])
        let farm = try store.createSeries(named: "Farm", lists: [SeriesList(name: "People", items: ["Cy"])])
        try store.merge([PuzzleCategory(name: "People", items: ["Dot"])], into: farm)
        #expect(try manor.series().lists == [people])
        var row = SetupSeries(all: [try manor.series(), try farm.series()])
        row.choice = .existing(farm.id)
        var draft = PuzzleDraft.blank()
        draft.categories[0].name = "People"
        #expect(row.list(for: 0, in: draft)?.items == ["Cy", "Dot"])
    }

    @MainActor
    @Test func aSeriesIsMadeOnItsOwnWithNoPuzzle() throws {
        let container = try PuzzleStore.makeContainer(inMemory: true)
        let editor = SeriesEditor(context: container.mainContext)
        var created: UUID?
        #expect(editor.create(named: " Manor ") { created = $0 } == nil)
        let id = try #require(created)
        #expect(try editor.store.allSeries().map(\.id) == [id])
        #expect(editor.create(named: "manor") { _ in Issue.record("made twice") } != nil)
    }
}
