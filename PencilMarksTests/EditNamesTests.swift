// Editing a saved puzzle's names changes the names and nothing else,
// except that new names are added to the puzzle's series.

import Foundation
import SwiftData
import Testing
@testable import PencilMarks

@MainActor
struct EditNamesTests {
    private let container: ModelContainer
    private let record: PuzzleRecord

    init() throws {
        container = try PuzzleStore.makeContainer(inMemory: true)
        record = try PuzzleStore(context: container.mainContext).addSamplePuzzle()
    }

    private func open() throws -> GridPuzzleSession {
        try GridPuzzleSession(record: record, context: container.mainContext)
    }

    @Test func newNamesAreTrimmedAndKeepEveryMark() throws {
        let session = try open()
        session.setMark(.yes, at: TestGrid.cell(0, 0, 1, 0))
        session.setMark(.no, at: TestGrid.cell(2, 1, 3, 1))
        session.setNotes("my notes")
        let marks = session.work.marks
        let clues = session.clues
        let ids = session.definition.categories.map(\.id)

        var draft = PuzzleDraft(title: session.title, definition: session.definition)
        draft.title = "  The New House "
        draft.categories[0].name = " Visitor "
        draft.categories[1].items[0] = " Scullery\n"
        #expect(session.setNames(from: draft))

        #expect(session.title == "The New House")
        #expect(session.definition.categories[0].name == "Visitor")
        #expect(session.definition.categories[1].items[0] == "Scullery")
        #expect(session.definition.categories.map(\.id) == ids)
        #expect(session.work.marks == marks)
        #expect(session.canUndo)
        #expect(session.clues == clues)
        #expect(session.notes == "my notes")

        let reopened = try open()
        #expect(reopened.definition == session.definition)
        #expect(reopened.title == "The New House")
        #expect(reopened.work.marks == marks)
    }

    @Test func namesWithProblemsChangeNothing() throws {
        let session = try open()
        let before = session.definition
        let original = PuzzleDraft(title: session.title, definition: before)

        var blankItem = original
        blankItem.categories[2].items[1] = "  "
        var blankCategory = original
        blankCategory.categories[1].name = ""
        var blankTitle = original
        blankTitle.title = " "
        var duplicate = original
        duplicate.categories[0].items[1] = duplicate.categories[0].items[0].uppercased()
        for draft in [blankItem, blankCategory, blankTitle, duplicate] {
            #expect(!session.setNames(from: draft))
        }
        #expect(session.definition == before)
        #expect(session.title == original.title)
    }

    @Test func aDifferentSizeIsRefused() throws {
        let session = try open()
        let before = session.definition
        let original = PuzzleDraft(title: session.title, definition: before)

        var fewerItems = original
        fewerItems.resize(categoryCount: 4, itemCount: 3)
        var fewerCategories = original
        fewerCategories.resize(categoryCount: 3, itemCount: 4)
        var moreItems = original
        moreItems.resize(categoryCount: 4, itemCount: 5)
        for index in moreItems.categories.indices { moreItems.categories[index].items[4] = "Extra" }
        #expect(moreItems.problems.isEmpty)
        for draft in [fewerItems, fewerCategories, moreItems] {
            #expect(!session.setNames(from: draft))
        }
        #expect(session.definition == before)
    }

    @Test func aCorrectedNameIsCorrectedInThePuzzlesSeries() throws {
        let store = PuzzleStore(context: container.mainContext)
        let series = try store.createSeries(named: "Manor")
        try store.add(record, to: series)
        let before = try series.series().lists
        let session = try open()
        var names = PuzzleDraft(title: session.title, definition: session.definition)
        names.categories[0].name = "Suspects"
        names.categories[0].items[0] = "Zebedee"

        #expect(session.setNames(from: names))
        let after = try series.series().lists
        #expect(after.map(\.name) == ["Suspects"] + before.dropFirst().map(\.name), "the list is renamed, not doubled")
        #expect(after[0].items == ["Zebedee"] + before[0].items.dropFirst(), "the name is changed where it was")
        #expect(Array(after.dropFirst()) == Array(before.dropFirst()))
        #expect(!container.mainContext.hasChanges)
    }

    @Test func aNameAnotherPuzzleUsesIsKeptAndTheNewOneAdded() throws {
        let store = PuzzleStore(context: container.mainContext)
        let series = try store.createSeries(named: "Manor")
        try store.add(record, to: series)
        try store.add(try store.addSamplePuzzle(), to: series)
        let before = try series.series().lists
        let session = try open()
        var names = PuzzleDraft(title: session.title, definition: session.definition)
        names.categories[0].items[0] = "Zebedee"

        #expect(session.setNames(from: names))
        let after = try series.series().lists
        #expect(after[0].items == before[0].items + ["Zebedee"])
        #expect(Array(after.dropFirst()) == Array(before.dropFirst()))
    }

    /// The repro from testing: a list renamed in the series editor came
    /// back as a second list when one name in another category was edited.
    @Test func aListRenamedInTheSeriesIsNotMadeAgainByEditingNames() throws {
        let store = PuzzleStore(context: container.mainContext)
        let series = try store.createSeries(named: "Manor")
        try store.add(record, to: series)
        var edited = try series.series()
        let renamedList = try #require(edited.lists.first)
        try edited.renameList(renamedList.id, to: "Guests and Household")
        try edited.removeItem(at: 0, in: renamedList.id)
        try store.updateSeries(series, to: edited)
        let before = try series.series().lists

        let session = try open()
        var names = PuzzleDraft(title: session.title, definition: session.definition)
        names.categories[1].items[0] = "Scullery"
        #expect(session.setNames(from: names))

        let after = try series.series().lists
        #expect(after.map(\.name) == before.map(\.name), "no list is made again")
        #expect(after[0] == before[0], "the renamed list is untouched")
        #expect(after[1].items == ["Scullery"] + before[1].items.dropFirst())
        #expect(Array(after.dropFirst(2)) == Array(before.dropFirst(2)))
    }

    /// The series can't take the change (its lists are damaged). The
    /// puzzle's own names are still saved, and the person is told.
    @Test func aSeriesThatCannotBeUpdatedIsReportedAndTheNamesStillSaved() throws {
        let store = PuzzleStore(context: container.mainContext)
        let series = try store.createSeries(named: "Manor")
        try store.add(record, to: series)
        series.listsData = Data("not lists".utf8)
        try container.mainContext.save()
        let session = try open()
        var names = PuzzleDraft(title: session.title, definition: session.definition)
        names.categories[0].items[0] = "Zebedee"

        #expect(session.setNames(from: names))
        #expect(try open().definition.categories[0].items[0] == "Zebedee")
        let message = try #require(session.saveError)
        #expect(message.contains("names were saved") && message.contains("series"))
        session.setNotes("later")
        #expect(session.saveError == nil, "the next save that works clears it")
    }

    @Test func anEditThatWorksReportsNothing() throws {
        let store = PuzzleStore(context: container.mainContext)
        try store.add(record, to: try store.createSeries(named: "Manor"))
        let session = try open()
        var names = PuzzleDraft(title: session.title, definition: session.definition)
        names.categories[0].items[0] = "Zebedee"
        #expect(session.setNames(from: names))
        #expect(session.saveError == nil)
    }

    @Test func newNamesOfAPuzzleInNoSeriesGoNowhere() throws {
        let store = PuzzleStore(context: container.mainContext)
        let series = try store.createSeries(named: "Manor")
        let session = try open()
        var names = PuzzleDraft(title: session.title, definition: session.definition)
        names.categories[0].items[0] = "Zebedee"

        #expect(session.setNames(from: names))
        #expect(try series.series().lists.isEmpty)
        #expect(record.seriesID == nil)
    }
}
