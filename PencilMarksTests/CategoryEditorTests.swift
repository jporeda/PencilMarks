// Tests the category sheet's rules against a real store: when a category is
// first saved, saving each change at once, Undo, and Cancel.

import Foundation
import SwiftData
import Testing
@testable import PencilMarks

@MainActor
struct CategoryEditorTests {
    private let container: ModelContainer
    private let record: SeriesRecord
    private var editor: SeriesEditor { SeriesEditor(context: container.mainContext) }

    init() throws {
        container = try PuzzleStore.makeContainer(inMemory: true)
        record = try PuzzleStore(context: container.mainContext).createSeries(
            named: "Manor", lists: [SeriesList(name: "People", items: ["Ada", "Ben", "Cy"])])
    }

    /// What is in the store now, as another reader of it would see.
    private func stored() throws -> [SeriesList] {
        let reader = ModelContext(container)
        return try #require(try reader.fetch(FetchDescriptor<SeriesRecord>()).first).series().lists
    }

    private func editing(_ index: Int?, suggestion: String = "") throws -> CategoryEditor {
        let series = try record.series()
        return CategoryEditor(editor: editor, series: series, category: index.map { series.lists[$0].id },
                              suggestion: suggestion)
    }

    @Test func aNewCategoryIsSavedOnceItsNameIsGood() throws {
        let category = try editing(nil)
        #expect(!category.commitName())
        #expect(category.nameProblemText == nil, "an empty name is not called a mistake")
        category.name = " people"
        #expect(!category.commitName())
        #expect(category.nameProblemText != nil)
        #expect(try stored().count == 1)
        category.name = " Places "
        #expect(try stored().count == 1, "not saved letter by letter")
        #expect(category.commitName())
        #expect(category.commitName(), "a second time does nothing")
        #expect(try stored().map(\.name) == ["People", "Places"])
        #expect(category.name == "Places" && category.hasNothingToLose)
    }

    @Test func cancelLeavesNothingBehindEvenIfTheFieldIsLeftAfterwards() throws {
        let category = try editing(nil, suggestion: "Places")
        #expect(category.name == "Places")
        #expect(!category.hasNothingToLose)
        category.close()
        #expect(!category.commitName())
        #expect(try stored().map(\.name) == ["People"])
    }

    @Test func everyItemIsSavedAtOnce() throws {
        let category = try editing(0)
        #expect(category.addItem("Dot", category.suggestedIcon(for: "Dot")) == nil)
        #expect(try stored()[0].items == ["Ada", "Ben", "Cy", "Dot"])
        #expect(category.addItem(" ben", .suggested(for: "Ben")) == "People already has Ben.")
        #expect(category.addItem("  ", .suggested(for: "")) != nil)
        let star = ItemIcon(symbol: "star.fill", color: .red)
        #expect(category.changeItem("Ada", to: "Adah", star) == nil)
        #expect(category.changeItem("Adah", to: "cy", star) == "People already has Cy.")
        #expect(try stored()[0].items == ["Adah", "Ben", "Cy", "Dot"])
        #expect(try stored()[0].icon(for: "Adah") == star)
    }

    @Test func aPastedListLeavesOutRepeatsAndCanBeTakenOut() throws {
        let category = try editing(0)
        let outcome = category.addItems(["Dot", "ada", "Eve", "dot"])
        #expect(outcome == PasteOutcome(added: ["Dot", "Eve"], leftOutCount: 2, problem: nil))
        #expect(try stored()[0].items == ["Ada", "Ben", "Cy", "Dot", "Eve"])
        #expect(category.removeItems(outcome.added) == nil)
        #expect(try stored()[0].items == ["Ada", "Ben", "Cy"])
    }

    @Test func undoPutsDeletedItemsBackWhereTheyWere() throws {
        let category = try editing(0)
        let before = try stored()[0]
        category.deleteItem("Ada")
        category.deleteItem("Ben")
        #expect(try stored()[0].items == ["Cy"])
        #expect(category.undoable?.name == "Ben")
        category.undoDelete()
        category.undoDelete()
        #expect(try stored()[0] == before, "names, order and icons")
        #expect(category.undoable == nil)
    }

    /// Another device adds, removes and renames items behind the open sheet.
    @Test func anItemIsFoundByNameWhenTheListHasChanged() throws {
        let category = try editing(0)
        #expect(editor.change(record) { series in
            try series.editList(series.lists[0].id) {
                try $0.removeItem(at: 0)
                try $0.addItem("Dot")
            }
        } == nil)
        #expect(category.changeItem("Ben", to: "Benno", .suggested(for: "Benno")) == nil)
        #expect(try stored()[0].items == ["Benno", "Cy", "Dot"])
        category.deleteItem("Cy")
        #expect(try stored()[0].items == ["Benno", "Dot"], "not the one now in its old place")

        category.deleteItem("Ada")
        #expect(category.failure != nil, "it is gone already")
        #expect(category.changeItem("Ada", to: "Adah", .suggested(for: "Adah")) != nil)
        #expect(try stored()[0].items == ["Benno", "Dot"])
    }

    @Test func undoPassesOverANameTypedInAgain() throws {
        let category = try editing(0)
        category.deleteItem("Ben")
        _ = category.addItem("ben", .suggested(for: "ben"))
        #expect(category.undoable == nil)
        category.undoDelete()
        #expect(try stored()[0].items == ["Ada", "Cy", "ben"])
    }

    @Test func aBadNewNameIsNotSavedAndTheOldOneCanBePutBack() throws {
        let category = try editing(0)
        category.name = ""
        #expect(!category.commitName())
        #expect(category.nameProblemText != nil && !category.hasNothingToLose)
        #expect(category.addItem("Dot", .suggested(for: "Dot")) == nil, "items are still saved")
        #expect(try stored()[0].name == "People")
        category.keepName()
        #expect(category.name == "People" && category.commitName())
        category.name = "Guests"
        #expect(category.commitName())
        #expect(try stored().map(\.name) == ["Guests"])
    }

    @Test func aCategoryIsDeletedAndNotSavedAgain() throws {
        let category = try editing(0)
        category.name = "Guests"
        #expect(category.deleteCategory())
        #expect(!category.commitName())
        #expect(try stored().isEmpty)
    }

    @Test func editingASeriesNeverChangesItsPuzzles() throws {
        let store = editor.store
        let puzzle = try store.addSamplePuzzle()
        try store.add(puzzle, to: record)
        let (saved, marks) = (puzzle.definitionData, puzzle.workData)
        let last = try record.series().lists.count - 1
        let category = try editing(last)
        category.name = "Something else"
        category.commitName()
        let names = try #require(category.saved).items
        _ = category.changeItem(names[0], to: "Renamed", .suggested(for: "Renamed"))
        category.deleteItem(names[1])
        #expect(category.deleteCategory())
        #expect(puzzle.definitionData == saved && puzzle.workData == marks)
    }

    @Test func aDeletedSeriesIsReportedNotCrashedOn() throws {
        let category = try editing(0)
        #expect(editor.delete(record) == nil)
        #expect(category.addItem("Dot", .suggested(for: "Dot")) == SeriesProblem.notFound.errorDescription)
    }
}
