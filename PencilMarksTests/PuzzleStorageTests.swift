// Tests that a puzzle and the work on it survive being saved and opened again.

import Foundation
import SwiftData
import Testing
@testable import PencilMarks

@MainActor
struct PuzzleStorageTests {
    private func draft() -> PuzzleDraft {
        PuzzleDraft(title: " Test ",
                    categories: [
                        PuzzleCategory(name: "A", items: ["a0", "a1", "a2"]),
                        PuzzleCategory(name: "B", items: ["b0", "b1", "b2"]),
                        PuzzleCategory(name: "C", items: ["c0", "c1", "c2"])
                    ],
                    clueTexts: ["First clue", "  ", "Second clue"])
    }

    @Test func workSurvivesReopening() throws {
        let container = try PuzzleStore.makeContainer(inMemory: true)
        let context = container.mainContext
        let record = try PuzzleStore(context: context).createGridPuzzle(from: draft())
        #expect(record.title == "Test")
        #expect(record.summary == "3 categories, 3 items each")

        let square = CellAddress(ItemRef(category: 0, item: 0), ItemRef(category: 1, item: 1))
        let session = try GridPuzzleSession(record: record, context: context)
        #expect(session.clues.map(\.text) == ["First clue", "Second clue"])
        session.setMark(.no, at: square)
        session.setHelp(HelpSettings(fillCrosses: true))
        session.setClueState(.done, id: session.clues[0].id)
        session.setNotes("my notes")

        let reopened = try GridPuzzleSession(record: record, context: context)
        #expect(reopened.mark(at: square).mark == .no)
        #expect(reopened.help.fillCrosses)
        #expect(reopened.clues[0].isDone)
        #expect(reopened.notes == "my notes")
        #expect(reopened.canUndo)
    }

    @Test func restartClearsMarksButKeepsNotes() throws {
        let container = try PuzzleStore.makeContainer(inMemory: true)
        let context = container.mainContext
        let record = try PuzzleStore(context: context).createGridPuzzle(from: draft())
        let session = try GridPuzzleSession(record: record, context: context)
        session.setMark(.no, at: CellAddress(ItemRef(category: 0, item: 0), ItemRef(category: 1, item: 1)))
        session.setClueState(.done, id: session.clues[0].id)
        session.setNotes("keep me")
        session.setFinished(true)
        session.restart()
        #expect(session.work.marks.isEmpty && session.canUndo)
        #expect(!session.clues[0].isDone)
        #expect(session.notes == "keep me")
        #expect(!session.isFinished)
    }

    @Test func incompleteDraftIsRefused() throws {
        let container = try PuzzleStore.makeContainer(inMemory: true)
        var incomplete = draft()
        incomplete.categories[0].items[0] = ""
        #expect(throws: PuzzleStoreError.self) {
            try PuzzleStore(context: container.mainContext).createGridPuzzle(from: incomplete)
        }
    }

    @Test func movingCluesMatchesListReordering() throws {
        let container = try PuzzleStore.makeContainer(inMemory: true)
        let context = container.mainContext
        var three = draft()
        three.clueTexts = ["1", "2", "3"]
        let session = try GridPuzzleSession(record: PuzzleStore(context: context).createGridPuzzle(from: three),
                                            context: context)
        session.moveClues(fromOffsets: IndexSet(integer: 0), toOffset: 3)
        #expect(session.clues.map(\.text) == ["2", "3", "1"])
    }
}
