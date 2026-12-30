// Editing a saved puzzle's names changes the names and nothing else,
// neither in the puzzle nor in its series.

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
        #expect(try series.series().lists == before, "the series keeps its own names")
        #expect(!container.mainContext.hasChanges)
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
