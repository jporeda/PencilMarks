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

    @Test func aDeletedPropertyComesBackWithItsPlaceAndValues() throws {
        var list = people
        try list.setValue("34", of: age.id, for: "Ada")
        let removed = try list.removeProperty(age.id)
        #expect(list.properties == [eyes] && list.value(of: age.id, for: "Ada") == nil)
        try list.restore(removed)
        #expect(list.properties == [age, eyes] && list.value(of: age.id, for: "Ada") == "34")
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

    @Test func aCorrectedCategoryNameKeepsItsPropertiesInTheNewList() throws {
        var list = people
        try list.setValue("34", of: age.id, for: "Ada")
        var series = PuzzleSeries(name: "Manor", lists: [list])
        let old = PuzzleCategory(name: "People", items: ["Ada", "Ben", "Cy"])
        let new = PuzzleCategory(name: "Guests", items: old.items)
        series.takeRenames(from: [old], to: [new], otherPuzzles: [[old]])
        let guests = try #require(series.list(named: "Guests"))
        #expect(guests.properties == [age, eyes] && guests.value(of: age.id, for: "Ada") == "34")
        #expect(series.list(named: "People")?.value(of: age.id, for: "Ada") == "34")
    }

    // MARK: Buttons

    @Test func buttonsAreOtherItemsValuesMostUsedFirstThenTheBuiltInOnes() throws {
        var list = people
        list.addItems(["Dot"])
        for (item, value) in [("Ada", "Green"), ("Ben", "violet"), ("Cy", "Violet"), ("Dot", "Violet")] {
            try list.setValue(value, of: eyes.id, for: item)
        }
        var choices = ValueChoices(property: eyes, in: list)
        #expect(choices.shared == ["Violet", "Green", "Brown", "Blue", "Hazel", "Gray"])
        #expect(ValueChoices(property: age, in: list).shared.isEmpty)
        #expect(choices.buttons(for: "Ada", typing: "gr") == ["Green", "Gray"])
        choices.note("Amber", for: "Ada")
        #expect(choices.shared.count == ValueChoices.most, "never more than fit")
        #expect(choices.buttons(for: "Ada").last == "Amber", "what an item had stays on its row")
        #expect(!choices.buttons(for: "Ben").contains("Amber"))
    }

    @Test func aTypedValueJoinsTheEndSoNoButtonMoves() throws {
        var list = people
        try list.setValue("34", of: age.id, for: "Ada")
        var choices = ValueChoices(property: age, in: list)
        choices.note("41", for: "Ben")
        choices.note("41", for: "Cy")
        choices.note(" ", for: "Cy")
        #expect(choices.buttons(for: "Cy") == ["34", "41"])
    }

    // MARK: Suggestions and words

    @Test func suggestionsAreNamesOnlyForKnownCategories() {
        #expect(PropertySuggestions.names(for: people) == ["Hair color", "Height", "Weight", "Left- or right-handed"])
        #expect(PropertySuggestions.names(forCategory: " suspects").count == 6)
        #expect(PropertySuggestions.names(forCategory: "Cakes").isEmpty)
        #expect(PropertySuggestions.invitation(forCategory: "Family") == "Add age, eye color and more")
        #expect(PropertySuggestions.invitation(forCategory: "Pets") == "Add properties")
        #expect(["Age", "Height (cm)", "Weight"].allSatisfy { ItemProperty(name: $0).usesNumbers })
        #expect(!ItemProperty(name: "Language").usesNumbers)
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
        #expect(editor.deleteProperty(age.id) == nil && editor.propertyUndo?.text == "Deleted Age")
        #expect(try stored().properties.isEmpty)
        #expect(editor.undoProperties() == nil && editor.propertyUndo == nil)
        #expect(try stored().value(of: age.id, for: "Ada") == "34")
        _ = editor.addProperties(["Height", "Weight"], offersUndo: true)
        #expect(editor.propertyUndo?.text == "Added 2 properties")
        _ = editor.undoProperties()
        #expect(try stored().properties == [age], "takes out just those")
    }

    @Test func savingAnItemSavesItsValuesUnderItsNewName() throws {
        _ = editor.addProperty("Age")
        let series = try record.series()
        let category = CategoryEditor(editor: SeriesEditor(context: container.mainContext), series: series,
                                      category: series.lists[0].id)
        let age = series.lists[0].properties[0]
        #expect(category.changeItem(at: 0, to: "Ben", .suggested(for: "Ben"), values: [age.id: "9"]) != nil)
        #expect(try stored().filledCount(for: "Ada") == 0, "a refused name saves nothing")
        #expect(category.changeItem(at: 0, to: "Adah", .suggested(for: "Adah"), values: [age.id: "34"]) == nil)
        #expect(try stored().value(of: age.id, for: "Adah") == "34")
    }
}
