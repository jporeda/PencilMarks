// Tests a category's properties: their names and values, what survives a
// rename, delete or Undo, the buttons offered, and the words shown.

import Foundation
import SwiftData
import Testing
@testable import PencilMarks

struct PropertyTests {
    private var people = SeriesList(name: "People", items: ["Ada", "Ben", "Cy"])
    private let age: ItemProperty, eyes: ItemProperty

    init() throws {
        age = try people.addProperty(" Age ")
        eyes = try people.addProperty("Eye color")
    }

    @Test func aListSavedBeforePropertiesOpensWithNone() throws {
        let old = #"{"id":"7B1E9A52-0B52-4C0E-9B0C-0D6C7B1B2C3D","name":"People","items":["Ada"]}"#
        let list = try JSONDecoder().decode(SeriesList.self, from: Data(old.utf8))
        #expect(list.items == ["Ada"] && list.properties.isEmpty && list.filledText(for: "Ada") == nil)
    }

    @Test func valuesAreKeptAsTypedAndAnEmptyOneIsNotFilledIn() throws {
        var list = people
        #expect(list.properties.map(\.name) == ["Age", "Eye color"])
        #expect(list.items.allSatisfy { list.filledCount(for: $0) == 0 }, "nothing is filled in unasked")
        try list.setValue(" light\nbrown ", of: eyes.id, for: "ada")
        #expect(list.value(of: eyes.id, for: "Ada") == "light brown")
        #expect(list.filledText(for: "Ada") == "1 of 2 filled in" && list.filledText(of: eyes.id) == "1 of 3")
        let saved = try JSONDecoder().decode(SeriesList.self, from: JSONEncoder().encode(list))
        #expect(saved == list)
        try list.setValue("  ", of: eyes.id, for: "Ada")
        #expect(list.value(of: eyes.id, for: "Ada") == nil)
        #expect(throws: SeriesProblem.notFound) { try list.setValue("x", of: UUID(), for: "Ada") }
        #expect(throws: SeriesProblem.notFound) { try list.setValue("x", of: age.id, for: "Zed") }
    }

    @Test func propertyNamesAreCheckedAndARenameOrMoveKeepsValues() throws {
        var list = people
        try list.setValue("34", of: age.id, for: "Ada")
        #expect(throws: SeriesProblem.missingPropertyName) { try list.addProperty(" ") }
        #expect(throws: SeriesProblem.duplicatePropertyName) { try list.addProperty("EYE COLOR") }
        #expect(throws: SeriesProblem.duplicatePropertyName) { try list.renameProperty(age.id, to: "eye color") }
        try list.renameProperty(age.id, to: "Years")
        try list.moveProperty(from: 0, to: 1)
        #expect(list.properties.map(\.name) == ["Eye color", "Years"])
        #expect(list.value(of: age.id, for: "Ada") == "34")
        #expect(list.addProperties(["Height", "years", " ", "height"]).map(\.name) == ["Height"])
    }

    @Test func anArchivedPropertyComesBackWithItsPlaceAndValues() throws {
        var list = people
        try list.setValue("34", of: age.id, for: "Ada")
        try list.archiveProperty(age.id)
        #expect(list.properties == [eyes] && list.archivedProperties.map(\.property) == [age])
        #expect(try JSONDecoder().decode(SeriesList.self, from: JSONEncoder().encode(list)) == list)
        try list.bringBackProperty(age.id)
        #expect(list.properties == [age, eyes] && list.archivedProperties.isEmpty)
        #expect(list.value(of: age.id, for: "Ada") == "34")
        try list.archiveProperty(age.id)
        #expect(try list.addProperty(" AGE ") == age, "adding its name again brings it back")
    }

    @Test func onlyPuzzlesMadeBeforeTheArchivingShowTheProperty() throws {
        var list = people
        let archived = Date(timeIntervalSince1970: 1000)
        try list.setValue("34", of: age.id, for: "Ada")
        try list.archiveProperty(age.id, on: archived)
        #expect(list.archivedProperties(for: "Ada", inPuzzleFrom: archived - 1) == [age])
        #expect(list.archivedProperties(for: "Ada", inPuzzleFrom: archived + 1).isEmpty)
        #expect(list.archivedProperties(for: "Ben", inPuzzleFrom: archived - 1).isEmpty, "nothing was filled in")
        try list.changeItem(at: 0, to: "Adah")
        #expect(list.archivedProperties(for: "Adah", inPuzzleFrom: archived - 1) == [age])
    }

    @Test func deletingForeverTakesTheValuesToo() throws {
        var list = people
        try list.setValue("34", of: age.id, for: "Ada")
        try list.archiveProperty(age.id)
        try list.removeProperty(age.id)
        #expect(list.archivedProperties.isEmpty && list.value(of: age.id, for: "Ada") == nil)
        #expect(throws: SeriesProblem.notFound) { try list.bringBackProperty(age.id) }
    }

    @Test func valuesFollowAnItemThatIsRenamedOrBroughtBack() throws {
        var list = people
        try list.setValue("34", of: age.id, for: "Ada")
        try list.changeItem(at: 0, to: "Adah")
        #expect(list.value(of: age.id, for: "Adah") == "34" && list.value(of: age.id, for: "Ada") == nil)
        let removed = try list.removeItem(at: 0)
        try list.addItem("Adah")
        #expect(list.value(of: age.id, for: "Adah") == nil, "a new item starts with nothing")
        try list.removeItem(at: 2)
        try list.restore(removed)
        #expect(list.value(of: age.id, for: "Adah") == "34")
    }

    // MARK: Combining two

    /// Only Ada has both and they differ; Ben has one, and Cy's are the same but for a capital.
    private func filledIn() throws -> SeriesList {
        var list = people
        for (item, one, other) in [("Ada", "34", "Brown"), ("Ben", "", "Hazel"), ("Cy", "gray", "Gray")] {
            try list.setValue(one, of: age.id, for: item)
            try list.setValue(other, of: eyes.id, for: item)
        }
        return list
    }

    @Test(arguments: [(PropertyCombination.Choice.first, "34"), (.second, "Brown"), (.both, "34, Brown")])
    func combiningFillsInWhatEitherHas(choice: PropertyCombination.Choice, value: String) throws {
        var list = try filledIn()
        var combination = try #require(PropertyCombination([eyes.id, age.id], in: list))
        #expect(combination.first == age && combination.kept == age.id && combination.conflicts.map(\.item) == ["Ada"])
        #expect(throws: ImportChoiceProblem.notChosen) { try list.combine(combination) }
        #expect(try list == filledIn(), "nothing changes while a choice is missing")
        combination.chooseForAll(choice)
        combination.kept = eyes.id
        try list.combine(combination)
        #expect(list.properties == [eyes] && list.archivedProperties.map(\.property) == [age])
        #expect(["Ada", "Ben", "Cy"].map { list.value(of: eyes.id, for: $0) } == [value, "Hazel", "Gray"])
        try list.bringBackProperty(age.id)
        #expect(list.value(of: age.id, for: "Ada") == "34" && list.value(of: age.id, for: "Ben") == nil, "archived as it was")
    }

    @Test func onlyTwoPropertiesOfTheCategoryAreCombined() {
        #expect(PropertyCombination([age.id], in: people) == nil)
        #expect(PropertyCombination([age.id, UUID()], in: people) == nil)
        #expect(PropertyCombination([age.id, eyes.id], in: people)?.openCount == 0, "nothing is filled in")
    }

    // MARK: Suggestions and words

    @Test func suggestionsAreNamesOnlyForKnownCategories() {
        #expect(PropertySuggestions.names(for: people, removed: .init()) == ["Hair color", "Height", "Weight", "Left- or right-handed"])
        #expect(PropertySuggestions.names(forCategory: " suspects").count == 6)
        #expect(PropertySuggestions.names(forCategory: "Cakes").isEmpty)
        #expect(PropertySuggestions.invitation(forCategory: "Family", removed: .init()) == "Add age, eye color and more")
        #expect(PropertySuggestions.invitation(forCategory: "Pets", removed: .init()) == "Add properties")
        #expect(["Age", "Height (cm)", "Weight"].allSatisfy { ItemProperty(name: $0).usesNumbers })
        #expect(!ItemProperty(name: "Language").usesNumbers)
    }

    @Test func aRemovedSuggestionStaysAwayUntilBroughtBack() throws {
        var removed = RemovedSuggestions()
        #expect(!removed.hasAny(forCategory: "People"))
        removed.remove(["Height", "Age"], forCategory: "People")
        // As it is when the app starts again.
        removed = try #require(RemovedSuggestions(rawValue: removed.rawValue))
        #expect(PropertySuggestions.names(for: people, removed: removed) == ["Hair color", "Weight", "Left- or right-handed"])
        #expect(!PropertySuggestions.names(forCategory: "Guests", removed: removed).contains("Age"), "nor for one like it")
        #expect(PropertySuggestions.names(forCategory: "Pets", removed: removed).contains("Age"), "but for other kinds")
        #expect(PropertySuggestions.invitation(forCategory: "People", removed: removed) == "Add properties")
        #expect(removed.hasAny(forCategory: "Family") && !removed.hasAny(forCategory: "Pets"))
        removed.bringBack(forCategory: "People")
        #expect(removed == RemovedSuggestions())
    }

    @Test func goingThroughItemsStartsAtTheFirstWithNothing() throws {
        var list = people
        try list.setValue("34", of: age.id, for: "Ada")
        var walk = FillWalk(list.items, in: list)
        #expect(walk.item == "Ben" && walk.text == "2 of 3. Next: Cy")
        walk.advance()
        walk.advance()
        #expect(walk.item == "Cy" && walk.text == "3 of 3. This is the last.")
        #expect(FillWalk(list.items, in: list, startingAt: "Ada").index == 0)
        #expect(FillWalk(["Ada"], in: list).text == nil)
    }

    @Test func aNamesPageSaysWhyItHasNoProperties() {
        let series = PuzzleSeries(name: "Manor", lists: [people, SeriesList(name: "Rooms", items: ["Hall"])])
        func text(_ item: String, _ category: String, _ series: PuzzleSeries?) -> String? {
            NameProperties(item: item, category: category, series: series).text
        }
        #expect(text("Ada", "People", nil) == "This puzzle is not in a series, so its names have no properties.")
        #expect(text("Rex", "Pets", series) == "The series Manor has no category called Pets.")
        #expect(text("Zed", "people", series) == "Zed is not in People in the series Manor.")
        #expect(text("Hall", "Rooms", series) == "Rooms has no properties yet.")
        #expect(text(" ada", "PEOPLE", series) == nil)
    }

    @Test func thePropertiesEndInTheMiddleOfARowWhenTheyScroll() {
        #expect(NamePage.height(of: 90, middles: [24, 72], within: 200) == 90)
        #expect(NamePage.height(of: 480, middles: [24, 72, 120, 168, 216], within: 200) == 168)
    }

    @Test func theBuildTimeIsReadAndIsInTheApp() {
        #expect(BuildTime.date(from: "1798397199\n") == Date(timeIntervalSince1970: 1_798_397_199))
        #expect(BuildTime.date(from: "soon") == nil)
        #expect(BuildTime.value != nil)
    }
}

/// Saving properties through a real store.
@MainActor
struct PropertyEditorTests {
    private let container: ModelContainer
    private let record: SeriesRecord
    private let editor: ListEditor

    init() throws {
        container = try PuzzleStore.makeContainer(inMemory: true)
        record = try PuzzleStore(context: container.mainContext).createSeries(
            named: "Manor", lists: [SeriesList(name: "People", items: ["Ada", "Ben"])])
        let series = try record.series()
        editor = ListEditor(editor: SeriesEditor(context: container.mainContext), series: series,
                            listID: series.lists[0].id)
    }

    private func stored() throws -> SeriesList {
        try #require(try ModelContext(container).fetch(FetchDescriptor<SeriesRecord>()).first).series().lists[0]
    }

    @Test func everyChangeIsSavedAtOnceAndCanBeUndone() throws {
        #expect(editor.addProperty("Age") == nil)
        #expect(editor.addProperty("age") == "The category already has a property with that name.")
        let age = try #require(editor.list?.properties.first)
        #expect(editor.setValue("34", of: age.id, for: "Ada") == nil)
        #expect(try stored().value(of: age.id, for: "Ada") == "34")
        #expect(editor.archiveProperty(age) == nil && editor.propertyUndo?.text == "Archived Age")
        #expect(try stored().properties.isEmpty)
        #expect(editor.undoProperties() == nil && editor.propertyUndo == nil)
        #expect(try stored().value(of: age.id, for: "Ada") == "34")
        _ = editor.addProperties(["Height", "Weight"], offersUndo: true)
        #expect(editor.propertyUndo?.text == "Added 2 properties")
        _ = editor.undoProperties()
        #expect(try stored().properties == [age], "takes out just those")
    }

    @Test func undoTakesTwoCombinedPropertiesApart() throws {
        _ = editor.addProperties(["Eyes", "Eye color"])
        let both = try #require(editor.list?.properties)
        _ = editor.setValue("Brown", of: both[0].id, for: "Ada")
        _ = editor.setValue("Hazel", of: both[1].id, for: "Ben")
        let before = try stored()
        let combination = try #require(PropertyCombination(Set(both.map(\.id)), in: before))
        #expect(editor.combineProperties(combination) == nil && editor.propertyUndo?.text == "Combined Eyes and Eye color")
        #expect(try stored().value(of: both[0].id, for: "Ben") == "Hazel" && stored().properties == [both[0]])
        #expect(editor.undoProperties() == nil)
        #expect(try stored().hasSameProperties(as: before))
    }

    @Test func cancelPutsBackThePropertiesAndWhatWasFilledIn() throws {
        _ = editor.addProperty("Age")
        let age = try #require(editor.list?.properties.first)
        _ = editor.setValue("34", of: age.id, for: "Ada")
        let before = editor.list
        #expect(editor.setValue("35", of: age.id, for: "Ada") == nil && editor.hasChangedProperties(since: before))
        _ = editor.setValue("34", of: age.id, for: "Ada")
        #expect(!editor.hasChangedProperties(since: before), "changed back is not a change")
        _ = editor.setValue("9", of: age.id, for: "Ben")
        _ = editor.addProperty("Height")
        _ = editor.changeList { try $0.renameProperty(age.id, to: "Years") }
        _ = editor.archiveProperty(age)
        #expect(editor.putBackProperties(of: before) == nil && editor.propertyUndo == nil)
        let list = try stored()
        #expect(list.properties == [age] && list.value(of: age.id, for: "Ada") == "34")
        #expect(list.value(of: age.id, for: "Ben") == nil)
    }

    @Test func savingAnItemSavesItsValuesUnderItsNewName() throws {
        _ = editor.addProperty("Age")
        let series = try record.series()
        let category = CategoryEditor(editor: SeriesEditor(context: container.mainContext), series: series,
                                      category: series.lists[0].id)
        let age = series.lists[0].properties[0]
        #expect(category.changeItem("Ada", to: "Ben", .suggested(for: "Ben"), values: [age.id: "9"]) != nil)
        #expect(try stored().filledCount(for: "Ada") == 0, "a refused name saves nothing")
        #expect(category.changeItem("Ada", to: "Adah", .suggested(for: "Adah"), values: [age.id: "34"]) == nil)
        #expect(try stored().value(of: age.id, for: "Adah") == "34")
    }
}
