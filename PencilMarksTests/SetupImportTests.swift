// Tests where categories read from a photo go in a new puzzle.

import Testing
@testable import PencilMarks

struct SetupImportTests {
    @Test func theFirstCategoryGivesThePuzzleItsSize() {
        var form = SetupForm(draft: .blank())
        var landing = SetupImportLanding(first: 1)
        #expect(landing.next(in: form) == 1)
        landing.makeRoom(for: 5, at: 1, in: &form)
        #expect(form.itemCount == 5 && form.categoryCount == 3)
    }

    @Test func aLaterCategoryOnlyMakesRoomWhenAllItsItemsAreNeeded() {
        var form = SetupForm(draft: .blank())
        form.setItemName("Ada", category: 0, item: 0)
        var landing = SetupImportLanding(first: 1)
        landing.makeRoom(for: 6, at: 1, in: &form)
        #expect(form.itemCount == 4, "names are ticked from the series instead")
        landing.makeRoom(for: 6, at: 1, in: &form, needsAll: true)
        #expect(form.itemCount == 6 && form.itemName(category: 0, item: 0) == "Ada")
        landing.makeRoom(for: 3, at: 1, in: &form, needsAll: true)
        #expect(form.itemCount == 6, "it never gets smaller")
    }

    @Test func moreCategoriesGoToBlankPlacesThenToNewOnes() {
        var form = SetupForm(draft: .blank())
        form.setCategoryName("People", category: 0)
        var landing = SetupImportLanding(first: 2)
        landing.makeRoom(for: 4, at: 2, in: &form)
        form.setCategoryName("Places", category: 2)
        #expect(landing.next(in: form) == 1)
        landing.makeRoom(for: 4, at: 1, in: &form)
        form.setCategoryName("Things", category: 1)
        #expect(landing.next(in: form) == 3)
        landing.makeRoom(for: 4, at: 3, in: &form)
        #expect(form.categoryCount == 4)
        form.resize(categoryCount: GridDefinition.categoryCountRange.upperBound, itemCount: 4)
        for category in 0..<form.categoryCount { form.setCategoryName("Kind \(category)", category: category) }
        #expect(landing.next(in: form) == nil)
    }

    @Test func keptItemsAreTickedByTheNameTheSeriesHas() throws {
        var list = SeriesList(name: "Location", items: ["The Gate", "The Barn"])
        var plan = CategoryImportPlan(CategoryImport(names: ["The Gates", "Cellar"], category: "Location"), into: list)
        plan.names.conflicts[0].choice = .keep
        try plan.apply(to: &list)
        #expect(plan.itemNames(in: list) == ["The Gate", "Cellar"])
    }

    @Test func importedCluesGoAfterTheTypedOnes() {
        var form = SetupForm(draft: .blank())
        form.clueText = "Ada has the map."
        form.addClues(["Ben is in the barn.", "Cy lost the key."])
        #expect(form.draft.clueTexts == ["Ada has the map.", "Ben is in the barn.", "Cy lost the key."])
        form.addClues([])
        #expect(form.draft.clueTexts.count == 3)
    }

    @Test func cluesChooseTheItemsTheyName() throws {
        let people = SeriesList(name: "People", items: ["Ada", "Ben", "Cy", "Dot", "Eve"])
        let places = SeriesList(name: "Places", items: ["The Attic", "Barn", "Cellar", "Den"])
        let things = SeriesList(name: "Things", items: ["Map", "Coin", "Key", "Lamp", "Rope"])
        let form = SeriesPuzzleForm(series: PuzzleSeries(name: "Manor", lists: [people, places, things]))
        let draft = form.draft(withClues: ["Eve took the key to the attic.", "Ben, not Dot, had the MAP.", "Cyril mapped it."])
        #expect(draft.categories.map(\.name) == ["People", "Places", "Things"])
        #expect(draft.categories[0].items == ["Ben", "Dot", "Eve", ""], "Cyril is not Cy")
        #expect(draft.categories[1].items == ["The Attic", "Barn", "Cellar", "Den"], "it has just enough")
        #expect(draft.categories[2].items == ["Map", "Key", "", ""])
        #expect(draft.clueTexts.count == 3)
    }

    @Test func aPuzzleGrowsToTheItemsItsCluesName() {
        let people = SeriesList(name: "People", items: ["Ada", "Ben", "Cy", "Dot", "Eve", "Flo"])
        let form = SeriesPuzzleForm(series: PuzzleSeries(name: "Manor", lists: [people]))
        #expect(form.draft(withClues: ["Ada, Ben, Cy, Dot and Eve came."]).categories[0].items == ["Ada", "Ben", "Cy", "Dot", "Eve"])
    }

    @Test func lettersTypedBeforeTheFieldIsClearedStartTheNextName() {
        let next = SeriesNameText.singleLine("Zed\nY", was: "", returned: "Zed")
        #expect(next.text == "Y" && !next.pressedReturn)
        #expect(SeriesNameText.singleLine("Zed\nYa", was: "Y", returned: "Zed").text == "Ya")
        #expect(SeriesNameText.singleLine("Zed\n", was: "", returned: "Zed").pressedReturn, "a second report of one Return")
        #expect(SeriesNameText.singleLine("Zed\n\nYa", was: "", returned: "Zed").text == "Ya", "Return pressed twice")
        #expect(SeriesNameText.singleLine("Zed\nYan", was: "", returned: nil).text == "Zed Yan", "a pasted name")
    }

    /// The field can show the last name without its line break for a moment more.
    @Test func lettersTypedAfterANameStillBeingClearedStartTheNextName() {
        func typed(_ new: String, was old: String, isClearing: Bool = true) -> String {
            SeriesNameText.singleLine(new, was: old, returned: "Ada", isClearing: isClearing).text
        }
        #expect(typed("AdaB", was: "") == "B")
        #expect(typed("AdaBe", was: "B") == "Be")
        #expect(typed("AdaBen", was: "") == "Ben", "several letters at once")
        #expect(typed("AdaBen", was: "", isClearing: false) == "AdaBen", "a name pasted later")
        #expect(typed("Adam", was: "Ada") == "Adam", "a longer name typed letter by letter")
        #expect(typed("Ada", was: "Ad") == "Ada", "the same name again")
    }
}
