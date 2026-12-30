// Tests saving series, putting puzzles in and out of them, and that a
// series never changes a saved puzzle.

import Foundation
import SwiftData
import Testing
@testable import PencilMarks

@MainActor
struct SeriesStorageTests {
    private let container: ModelContainer
    private var store: PuzzleStore { PuzzleStore(context: container.mainContext) }

    init() throws {
        container = try PuzzleStore.makeContainer(inMemory: true)
    }

    private func draft(title: String = "Test", people: [String] = ["Ada", "Ben", "Cy"]) -> PuzzleDraft {
        PuzzleDraft(title: title,
                    categories: [
                        PuzzleCategory(name: "People", items: people),
                        PuzzleCategory(name: "Places", items: ["Attic", "Garden", "Cellar"]),
                        PuzzleCategory(name: "Things", items: ["Key", "Rope", "Lamp"])
                    ],
                    clueTexts: ["A clue"])
    }

    @Test func aNewPuzzleInASeriesAddsItsNames() throws {
        let series = try store.createSeries(named: " Manor ",
                                            lists: [SeriesList(name: "People", items: ["Dot", "ada"])])
        #expect(series.title == "Manor")
        let puzzle = try store.createGridPuzzle(from: draft(), in: series)
        #expect(puzzle.seriesID == series.id)
        #expect(try store.series(for: puzzle)?.id == series.id)
        #expect(try store.puzzles(in: series).map(\.id) == [puzzle.id])
        #expect(!container.mainContext.hasChanges)

        let lists = try series.series().lists
        #expect(lists.map(\.name) == ["People", "Places", "Things"])
        #expect(lists[0].items == ["Dot", "ada", "Ben", "Cy"])
        let definition = try JSONDecoder().decode(GridDefinition.self, from: puzzle.definitionData)
        #expect(definition.categories[0].items == ["Ada", "Ben", "Cy"], "the puzzle keeps its own spelling")
    }

    @Test func aPuzzleSavedWithoutASeriesIsInNone() throws {
        let series = try store.createSeries(named: "Manor")
        let puzzle = try store.createGridPuzzle(from: draft())
        #expect(puzzle.seriesID == nil)
        #expect(try store.series(for: puzzle) == nil)
        #expect(try store.puzzles(in: series).isEmpty)
        #expect(try series.series().lists.isEmpty)
    }

    @Test func anIncompleteDraftLeavesTheSeriesAlone() throws {
        let series = try store.createSeries(named: "Manor")
        var incomplete = draft()
        incomplete.categories[2].items[0] = ""
        #expect(throws: PuzzleStoreError.self) { try store.createGridPuzzle(from: incomplete, in: series) }
        #expect(try series.series().lists.isEmpty)
        #expect(try store.puzzles(in: series).isEmpty)
    }

    @Test func addingAndRemovingAnExistingPuzzle() throws {
        let series = try store.createSeries(named: "Manor")
        let puzzle = try store.createGridPuzzle(from: draft())
        let worked = puzzle.updatedAt
        try store.add(puzzle, to: series)
        #expect(puzzle.seriesID == series.id)
        #expect(puzzle.updatedAt == worked, "joining a series is not work on the puzzle")
        #expect(try series.series().lists.map(\.items.count) == [3, 3, 3])

        let session = try GridPuzzleSession(record: puzzle, context: container.mainContext)
        var names = PuzzleDraft(title: session.title, definition: session.definition)
        names.categories[0].items[0] = "Zed"
        #expect(session.setNames(from: names))
        #expect(try series.series().lists[0].items == ["Ada", "Ben", "Cy"], "a name changed in a puzzle stays there")
        try store.add(puzzle, to: series)
        #expect(try series.series().lists[0].items == ["Ada", "Ben", "Cy"], "adding again changes nothing")

        try store.removeFromSeries(puzzle)
        #expect(puzzle.seriesID == nil)
        #expect(try store.puzzles(in: series).isEmpty)
        #expect(try series.series().lists[0].items.count == 3, "the series keeps its names")
    }

    @Test func movingAPuzzleToAnotherSeries() throws {
        let manor = try store.createSeries(named: "Manor")
        let village = try store.createSeries(named: "Village")
        let puzzle = try store.createGridPuzzle(from: draft(), in: manor)
        try store.add(puzzle, to: village)
        #expect(try store.puzzles(in: manor).isEmpty)
        #expect(try store.puzzles(in: village).map(\.id) == [puzzle.id])
        #expect(try store.allSeries().map(\.title) == ["Manor", "Village"])
    }

    @Test func editingASeriesIsSavedAndLeavesPuzzlesAlone() throws {
        let record = try store.createSeries(named: "Manor")
        let puzzle = try store.createGridPuzzle(from: draft(), in: record)
        let saved = puzzle.definitionData

        var series = try record.series()
        let people = try #require(series.list(named: "people")).id
        try series.editList(people) { try $0.changeItem(at: 0, to: "Adelaide") }
        try series.removeList(try #require(series.list(named: "Things")).id)
        try series.rename(to: "The Manor")
        try store.updateSeries(record, to: series)
        try store.renameSeries(record, to: " Manor House ")

        #expect(record.title == "Manor House")
        let reread = try record.series()
        #expect(reread.lists.map(\.name) == ["People", "Places"])
        #expect(reread.lists[0].items == ["Adelaide", "Ben", "Cy"])
        #expect(puzzle.definitionData == saved)
        #expect(puzzle.seriesID == record.id)
    }

    /// Two devices can each make a series called the same before they have synced.
    @Test func seriesWithTheSameNameCanBothBeEdited() throws {
        let first = try store.createSeries(named: "Manor")
        let second = SeriesRecord(title: "manor")
        second.listsData = try JSONEncoder().encode([SeriesList(name: "People", items: ["Ada"])])
        store.context.insert(second)
        try store.context.save()
        for record in [first, second] {
            var series = try record.series()
            try series.addList(named: "Rooms")
            try store.updateSeries(record, to: series)
            #expect(try record.series().lists.last?.name == "Rooms")
        }
        try store.renameSeries(second, to: "Village")
        #expect(throws: SeriesProblem.duplicateSeriesName) { try store.renameSeries(second, to: "Manor") }
    }

    @Test func badSeriesNamesAndListsAreRefused() throws {
        let manor = try store.createSeries(named: "Manor")
        let village = try store.createSeries(named: "Village")
        #expect(throws: SeriesProblem.missingSeriesName) { try store.createSeries(named: "  ") }
        #expect(throws: SeriesProblem.duplicateSeriesName) { try store.createSeries(named: " manor ") }
        #expect(throws: SeriesProblem.duplicateSeriesName) { try store.renameSeries(village, to: "MANOR") }
        #expect(throws: SeriesProblem.missingSeriesName) { try store.renameSeries(village, to: "") }
        #expect(throws: SeriesProblem.duplicateItemName) {
            try store.createSeries(named: "Town", lists: [SeriesList(name: "A", items: ["x", "X"])])
        }
        let bad = PuzzleSeries(id: village.id, name: "Village", lists: [SeriesList(name: " ")])
        #expect(throws: SeriesProblem.missingListName) { try store.updateSeries(village, to: bad) }
        try store.renameSeries(manor, to: "MANOR")
        #expect(try store.allSeries().map(\.title) == ["MANOR", "Village"])
        #expect(try village.series().lists.isEmpty)
        #expect(!container.mainContext.hasChanges)
    }

    @Test func aNewSeriesThatIsDiscardedLeavesAnyPuzzleWhole() throws {
        let series = try store.createSeries(named: "Manor")
        let other = try store.createSeries(named: "Village")
        let puzzle = try store.createGridPuzzle(from: draft(), in: series)
        let elsewhere = try store.createGridPuzzle(from: draft(title: "Other"), in: other)
        let square = CellAddress(ItemRef(category: 0, item: 0), ItemRef(category: 1, item: 1))
        let session = try GridPuzzleSession(record: puzzle, context: container.mainContext)
        session.setMark(.yes, at: square)
        session.setNotes("my notes")
        let definition = puzzle.definitionData
        let work = puzzle.workData

        try store.discardNewSeries(series)

        #expect(try store.allSeries().map(\.title) == ["Village"])
        #expect(puzzle.seriesID == nil)
        #expect(elsewhere.seriesID == other.id)
        #expect(puzzle.definitionData == definition)
        #expect(puzzle.workData == work)
        let reopened = try GridPuzzleSession(record: puzzle, context: container.mainContext)
        #expect(reopened.mark(at: square).mark == .yes)
        #expect(reopened.notes == "my notes")
        #expect(reopened.clues.map(\.text) == ["A clue"])
        #expect(reopened.definition.categories[0].items == ["Ada", "Ben", "Cy"])
        #expect(try container.mainContext.fetchCount(FetchDescriptor<PuzzleRecord>()) == 2)
    }
}
