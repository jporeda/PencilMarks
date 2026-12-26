// Tests what the series screens show and do, without the screens: the
// rows of the list of series, the edits that ask for a name, and the
// actions that put a puzzle in and out of a series.

import Foundation
import SwiftData
import Testing
@testable import PencilMarks

@MainActor
struct SeriesScreensTests {
    private let container: ModelContainer
    private var store: PuzzleStore { PuzzleStore(context: container.mainContext) }
    private var editor: SeriesEditor { SeriesEditor(context: container.mainContext) }

    init() throws {
        container = try PuzzleStore.makeContainer(inMemory: true)
    }

    private func series() -> PuzzleSeries {
        PuzzleSeries(name: "Manor", lists: [SeriesList(name: "People", items: ["Ada", "Ben"]),
                                            SeriesList(name: "Places", items: ["Attic"])])
    }

    // MARK: Rows

    @Test func entriesCountPuzzlesAndSortByName() {
        let a = UUID(), b = UUID(), c = UUID()
        let entries = SeriesEntries.make(series: [(b, "beach"), (c, "Cabin"), (a, "Attic")],
                                         puzzleSeriesIDs: [b, nil, b, a, UUID()])
        #expect(entries.map(\.name) == ["Attic", "beach", "Cabin"])
        #expect(entries.map(\.puzzleCount) == [1, 2, 0])
        #expect(entries.map(\.puzzleCountText) == ["1 puzzle", "2 puzzles", "No puzzles"])
    }

    @Test func entriesWithOneNameKeepOneOrder() {
        let a = UUID(), b = UUID()
        let one = SeriesEntries.make(series: [(a, "Same"), (b, "Same")], puzzleSeriesIDs: [])
        let other = SeriesEntries.make(series: [(b, "Same"), (a, "Same")], puzzleSeriesIDs: [])
        #expect(one == other)
    }

    // MARK: Edits that ask for a name

    @Test func eachEditStartsWithTheNameItChanges() {
        let series = series()
        let people = series.lists[0].id
        #expect(SeriesNameEdit.renameSeries.startingText(in: series) == "Manor")
        #expect(SeriesNameEdit.renameList(people).startingText(in: series) == "People")
        #expect(SeriesNameEdit.renameItem(list: people, index: 1).startingText(in: series) == "Ben")
        #expect(SeriesNameEdit.addList.startingText(in: series) == "")
        #expect(SeriesNameEdit.addItem(list: people).startingText(in: series) == "")
        #expect(SeriesNameEdit.renameItem(list: people, index: 9).startingText(in: series) == "")
        #expect(SeriesNameEdit.renameList(UUID()).startingText(in: series) == "")
    }

    @Test func eachEditChangesOnlyWhatItNames() throws {
        var series = series()
        let people = series.lists[0].id
        try SeriesNameEdit.renameSeries.apply(" Lodge ", to: &series)
        try SeriesNameEdit.renameList(people).apply("Guests", to: &series)
        try SeriesNameEdit.addItem(list: people).apply("Cy", to: &series)
        try SeriesNameEdit.renameItem(list: people, index: 0).apply("Adah", to: &series)
        try SeriesNameEdit.addList.apply("Things", to: &series)
        #expect(series.name == "Lodge")
        #expect(series.lists.map(\.name) == ["Guests", "Places", "Things"])
        #expect(series.lists[0].items == ["Adah", "Ben", "Cy"])
        #expect(series.lists[1].items == ["Attic"])
    }

    @Test func aRefusedNameLeavesTheSeriesAlone() {
        var series = series()
        let before = series
        let people = series.lists[0].id
        #expect(throws: SeriesProblem.duplicateItemName) {
            try SeriesNameEdit.addItem(list: people).apply(" ada ", to: &series)
        }
        #expect(throws: SeriesProblem.duplicateListName) {
            try SeriesNameEdit.addList.apply("places", to: &series)
        }
        #expect(throws: SeriesProblem.missingSeriesName) {
            try SeriesNameEdit.renameSeries.apply("  ", to: &series)
        }
        #expect(series == before)
    }

    @Test func onlyANameInAListCanBeRemovedFromItsSheet() throws {
        var series = series()
        let people = series.lists[0].id
        #expect(SeriesNameEdit.renameItem(list: people, index: 0).canRemove)
        #expect(!SeriesNameEdit.renameList(people).canRemove)
        try SeriesNameEdit.renameItem(list: people, index: 0).remove(from: &series)
        #expect(series.lists[0].items == ["Ben"])
        #expect(throws: SeriesProblem.notFound) { try SeriesNameEdit.renameList(people).remove(from: &series) }
        #expect(series.lists.count == 2)
    }

    @Test func returnInANameFieldIsNotALineBreak() {
        #expect(SeriesNameText.singleLine("Ada\n", was: "Ada") == ("Ada", true))
        #expect(SeriesNameText.singleLine("A\nda", was: "Ada") == ("Ada", true))
        #expect(SeriesNameText.singleLine("Adah", was: "Ada") == ("Adah", false))
        #expect(SeriesNameText.singleLine("Ada\nLovelace", was: "") == ("Ada Lovelace", false))
    }

    // MARK: Saving

    @Test func aChangeIsSavedAndARefusedOneSaysWhy() throws {
        let record = try store.createSeries(named: "Manor", lists: series().lists)
        let people = try record.series().lists[0].id
        #expect(editor.change(record) { try $0.addItem("Cy", to: people) } == nil)
        #expect(try record.series().lists[0].items == ["Ada", "Ben", "Cy"])

        let problem = editor.change(record) { try $0.addItem("ben", to: people) }
        #expect(problem == SeriesProblem.duplicateItemName.errorDescription)
        #expect(try record.series().lists[0].items == ["Ada", "Ben", "Cy"])
        #expect(!container.mainContext.hasChanges)
    }

    @Test func renamingToAnotherSeriesNameSaysWhy() throws {
        try store.createSeries(named: "Lodge")
        let record = try store.createSeries(named: "Manor")
        let problem = editor.change(record) { try SeriesNameEdit.renameSeries.apply("lodge", to: &$0) }
        #expect(problem == SeriesProblem.duplicateSeriesName.errorDescription)
        #expect(record.title == "Manor")
    }

    @Test func aPuzzleGoesIntoANewSeriesThenAnotherThenNone() throws {
        let puzzle = try store.addSamplePuzzle()
        #expect(editor.add(puzzle, toNewSeriesNamed: " Manor ") == nil)
        let manor = try #require(try store.series(for: puzzle))
        #expect(manor.title == "Manor")
        #expect(try !manor.series().lists.isEmpty, "the puzzle's names went into the series")

        let lodge = try store.createSeries(named: "Lodge")
        #expect(editor.add(puzzle, to: lodge) == nil)
        #expect(puzzle.seriesID == lodge.id)

        #expect(editor.removeFromSeries(puzzle) == nil)
        #expect(puzzle.seriesID == nil)
        #expect(try store.allSeries().count == 2)
    }

    @Test func aNewSeriesWithATakenOrEmptyNameIsRefused() throws {
        try store.createSeries(named: "Manor")
        let puzzle = try store.addSamplePuzzle()
        #expect(editor.add(puzzle, toNewSeriesNamed: "manor") == SeriesProblem.duplicateSeriesName.errorDescription)
        #expect(editor.add(puzzle, toNewSeriesNamed: "  ") == SeriesProblem.missingSeriesName.errorDescription)
        #expect(puzzle.seriesID == nil)
        #expect(try store.allSeries().count == 1)
    }

    @Test func deletingASeriesLeavesItsPuzzleWithItsNames() throws {
        let puzzle = try store.addSamplePuzzle()
        let definition = puzzle.definitionData
        #expect(editor.add(puzzle, toNewSeriesNamed: "Manor") == nil)
        let manor = try #require(try store.series(for: puzzle))
        #expect(editor.delete(manor) == nil)
        #expect(puzzle.seriesID == nil)
        #expect(puzzle.definitionData == definition)
        #expect(try store.allSeries().isEmpty)
    }
}
