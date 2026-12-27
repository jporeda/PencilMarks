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
                                         puzzles: [(b, false), (nil, false), (b, true), (b, false), (a, true),
                                                   (UUID(), false)])
        #expect(entries.map(\.name) == ["Attic", "beach", "Cabin"])
        #expect(entries.map(\.countText) == ["1 finished", "2 in progress, 1 finished", "No puzzles yet"])
    }

    @Test func entriesWithOneNameKeepOneOrder() {
        let a = UUID(), b = UUID()
        let one = SeriesEntries.make(series: [(a, "Same"), (b, "Same")], puzzles: [])
        let other = SeriesEntries.make(series: [(b, "Same"), (a, "Same")], puzzles: [])
        #expect(one == other)
    }

    // MARK: Edits that ask for a name

    @Test func eachEditStartsWithTheNameItChanges() {
        let series = series()
        #expect(SeriesNameEdit.renameSeries.startingText(in: series) == "Manor")
        #expect(SeriesNameEdit.newSeries.startingText(in: series) == "")
    }

    @Test func renamingChangesOnlyTheSeriesName() throws {
        var series = series()
        let lists = series.lists
        try SeriesNameEdit.renameSeries.apply(" Lodge ", to: &series)
        #expect(series.name == "Lodge")
        #expect(series.lists == lists)
    }

    @Test func anEditedCategoryTakesItsOwnPlace() throws {
        var series = series()
        let people = series.lists[0]
        try series.renameList(people.id, to: " Guests ")
        try series.editList(people.id) { try $0.addItem("Cy") }
        #expect(series.lists.map(\.name) == ["Guests", "Places"])
        #expect(series.lists[0].items == ["Ada", "Ben", "Cy"])

        let before = series
        #expect(series.problemWithList(named: "places", replacing: people.id) == .duplicateListName)
        #expect(series.problemWithList(named: "GUESTS", replacing: people.id) == nil, "its own name")
        #expect(throws: SeriesProblem.duplicateListName) { try series.renameList(people.id, to: "places") }
        #expect(throws: SeriesProblem.notFound) { try series.renameList(UUID(), to: "New") }
        #expect(series == before)
    }

    @Test func aRefusedNameLeavesTheSeriesAlone() {
        var series = series()
        let before = series
        #expect(throws: SeriesProblem.missingSeriesName) {
            try SeriesNameEdit.renameSeries.apply("  ", to: &series)
        }
        #expect(series == before)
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
