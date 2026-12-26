// Tests filling a category of a puzzle being set up from a series list,
// and what a picker is told about the choices already made.

import Foundation
import Testing
@testable import PencilMarks

struct SeriesChoicesTests {
    private let people = SeriesList(name: "People", items: ["Ada", "Ben", "Cy", "Dot", "Eve", "Fay"])
    private let places = SeriesList(name: "Places", items: ["Library", "Garden", "Attic", "Cellar"])
    private var series: PuzzleSeries { PuzzleSeries(name: "Manor", lists: [people, places]) }

    @Test func fillUsesTheListsOrderAndSpelling() {
        var draft = PuzzleDraft.blank(categoryCount: 3, itemCount: 4)
        let id = draft.categories[1].id
        draft.fill(category: 1, from: people, choosing: ["eve", " Ben ", "FAY", "Ada"])
        #expect(draft.categories[1].name == "People")
        #expect(draft.categories[1].items == ["Ada", "Ben", "Eve", "Fay"])
        #expect(draft.categories[1].id == id)
        #expect(draft.categories[0].name.isEmpty)
        #expect(draft.categories[0].items == ["", "", "", ""])
    }

    @Test func fillWithTooFewLeavesBlanksAndReplacesWhatWasThere() {
        var draft = PuzzleDraft.blank(categoryCount: 3, itemCount: 4)
        draft.categories[0] = PuzzleCategory(name: "Old", items: ["w", "x", "y", "z"])
        draft.fill(category: 0, from: people, choosing: ["Cy", "Nobody"])
        #expect(draft.categories[0].items == ["Cy", "", "", ""])
        draft.fill(category: 0, from: people, choosing: [])
        #expect(draft.categories[0].items == ["", "", "", ""])
        #expect(draft.categories[0].name == "People")
    }

    @Test func fillWithTooManyKeepsTheSizeAndIgnoresABadIndex() {
        var draft = PuzzleDraft.blank(categoryCount: 3, itemCount: 3)
        draft.fill(category: 2, from: people, choosing: Set(people.items))
        #expect(draft.categories[2].items == ["Ada", "Ben", "Cy"])
        let before = draft
        draft.fill(category: 3, from: people, choosing: ["Ada"])
        draft.fill(category: -1, from: people, choosing: ["Ada"])
        #expect(draft == before)
    }

    @Test func aFilledDraftCanBeSaved() {
        var draft = PuzzleDraft.blank(categoryCount: 3, itemCount: 3)
        draft.title = "T"
        draft.fill(category: 0, from: people, choosing: ["Ada", "Ben", "Cy"])
        draft.fill(category: 1, from: places, choosing: ["Attic", "Garden", "Cellar"])
        draft.categories[2] = PuzzleCategory(name: "Things", items: ["Key", "Rope", "Lamp"])
        #expect(draft.problems.isEmpty)
    }

    @Test func pickerKnowsWhatIsUsedAndTicked() {
        var draft = PuzzleDraft.blank(categoryCount: 3, itemCount: 3)
        draft.fill(category: 0, from: people, choosing: ["Ada", "Dot"])
        draft.categories[1].name = " places "
        draft.categories[1].items = ["GARDEN", "Somewhere new", ""]
        #expect(draft.list(for: 0, in: series)?.id == people.id)
        #expect(draft.list(for: 1, in: series)?.id == places.id)
        #expect(draft.list(for: 2, in: series) == nil)
        #expect(draft.list(for: 7, in: series) == nil)
        #expect(draft.listsUsedElsewhere(than: 2, in: series) == [people.id, places.id])
        #expect(draft.listsUsedElsewhere(than: 0, in: series) == [places.id])
        #expect(draft.chosenItems(of: people, in: 0) == ["Ada", "Dot"])
        #expect(draft.chosenItems(of: places, in: 1) == ["Garden"])
        #expect(draft.chosenItems(of: places, in: 2).isEmpty)
        #expect(draft.chosenItems(of: places, in: 9).isEmpty)
    }

    @Test func tickedNamesFillBackToTheSameNames() {
        var draft = PuzzleDraft.blank(categoryCount: 3, itemCount: 3)
        draft.fill(category: 0, from: people, choosing: ["Fay", "Ada", "Cy"])
        let filled = draft
        draft.fill(category: 0, from: people, choosing: draft.chosenItems(of: people, in: 0))
        #expect(draft == filled)
    }

    // MARK: The setup form

    private func typedForm() -> SetupForm {
        SetupForm(draft: PuzzleDraft(
            title: "T",
            categories: ["A", "B", "C"].map { name in
                PuzzleCategory(name: name, items: (1...5).map { "\(name)\($0)" })
            },
            clueTexts: []))
    }

    @Test func formFillSurvivesLoweringAndRaisingTheCount() {
        var form = typedForm()
        form.fill(category: 0, from: people, choosing: ["Ada", "Ben", "Cy", "Dot", "Eve"])
        form.resize(categoryCount: 3, itemCount: 3)
        form.resize(categoryCount: 3, itemCount: 5)
        #expect(form.categoryName(0) == "People")
        #expect(form.draft.categories[0].items == ["Ada", "Ben", "Cy", "Dot", "Eve"])
        #expect(form.draft.categories[1].items == ["B1", "B2", "B3", "B4", "B5"])
    }

    @Test func formFillForgetsHiddenTypedNamesOfThatCategoryOnly() {
        var form = typedForm()
        form.resize(categoryCount: 3, itemCount: 3)
        form.fill(category: 0, from: people, choosing: ["Ada", "Ben", "Cy"])
        form.resize(categoryCount: 3, itemCount: 5)
        #expect(form.draft.categories[0].items == ["Ada", "Ben", "Cy", "", ""])
        #expect(form.draft.categories[1].items == ["B1", "B2", "B3", "B4", "B5"])
    }

    @Test func formFillWorksOnACategoryAddedByResizing() {
        var form = typedForm()
        form.resize(categoryCount: 4, itemCount: 5)
        form.fill(category: 3, from: places, choosing: ["Attic"])
        form.fill(category: 4, from: places, choosing: ["Attic"])
        #expect(form.categoryCount == 4)
        #expect(form.draft.categories[3].items == ["Attic", "", "", "", ""])
        form.resize(categoryCount: 3, itemCount: 5)
        form.resize(categoryCount: 4, itemCount: 5)
        #expect(form.categoryName(3) == "Places")
        #expect(form.draft.categories[3].items == ["Attic", "", "", "", ""])
    }
}
