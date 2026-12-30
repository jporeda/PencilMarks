// One thing the person does is one save, of only what it changed.

import Foundation
import SwiftData
import Testing
@testable import PencilMarks

private let cell = TestGrid.cell

@MainActor
struct FewerSavesTests {
    /// Counts the saves of a session.
    private final class Saves { var count = 0 }

    private let container: ModelContainer
    private let record: PuzzleRecord
    private let saves = Saves()
    private let session: GridPuzzleSession

    init() throws {
        container = try PuzzleStore.makeContainer(inMemory: true)
        record = try PuzzleStore(context: container.mainContext).addSamplePuzzle()
        session = try GridPuzzleSession(record: record, context: container.mainContext, saver: { [saves] context in
            saves.count += 1
            try context.save()
        })
    }

    @Test(arguments: SessionChange.allCases)
    func oneActionIsOneSave(_ change: SessionChange) {
        session.setMark(.yes, at: cell(0, 0, 1, 0))
        session.setMark(.no, at: cell(0, 3, 1, 3))
        session.undo()
        session.setClueState(.done, id: session.clues[0].id)
        session.setFinished(true)
        let before = saves.count
        change.apply(to: session)
        #expect(saves.count == before + 1)
    }

    @Test func whatAButtonOffersIsOneSave() throws {
        let square = cell(0, 0, 1, 0)
        session.tap(square, with: .match)
        var before = saves.count
        session.accept(try #require(session.status?.offer))
        #expect(saves.count == before + 1 && session.mark(at: cell(0, 1, 1, 0)).mark == .no)
        session.deleteClue(id: try #require(session.place.clueID))
        before = saves.count
        session.bringBackClue()
        #expect(saves.count == before + 1)
        before = saves.count
        session.undo()
        session.redo()
        #expect(saves.count == before + 2)
        for offer in [PuzzleOffer.clearCrosses(of: square, count: 6), .doThisEveryTime, .markAsFinished] {
            if case .clearCrosses = offer { session.setMark(.blank, at: square) }
            before = saves.count
            session.accept(offer)
            #expect(saves.count == before + 1, "\(offer)")
        }
        before = saves.count
        session.addClues(["One more", "", "And another"])
        #expect(saves.count == before + 1 && session.clues.last?.text == "And another")
    }

    @Test func aHintIsOneSave() async throws {
        // From a match, the crosses beside it follow.
        session.setMark(.yes, at: cell(0, 0, 1, 0))
        await session.askForHint()
        guard case let .found(hint) = session.hint else {
            Issue.record("no hint to use")
            return
        }
        let before = saves.count
        session.useHint()
        let square = try #require(hint.squares.first)
        #expect(saves.count == before + 1 && session.work.mark(at: square) == hint.mark)
    }

    /// Parts that didn't change keep the very bytes they had.
    @Test func aMarkWritesNoOtherPart() {
        // The app itself writes no spaces, so writing a part again would show.
        for part in [\PuzzleRecord.definitionData, \.cluesData, \.helpData] as [ReferenceWritableKeyPath<PuzzleRecord, Data>] {
            record[keyPath: part] += Data(" ".utf8)
        }
        let (definition, clues, help, work) = (record.definitionData, record.cluesData, record.helpData, record.workData)
        session.tap(cell(0, 0, 1, 0))
        #expect(record.definitionData == definition && record.cluesData == clues && record.helpData == help)
        #expect(record.workData != work && session.saveError == nil && session.lock == nil)
    }

    @Test func nothingChangedIsNotSavedAndIsNoWork() {
        let (count, updated) = (saves.count, record.updatedAt)
        session.setNotes(session.notes)
        session.setHelp(session.help)
        session.setFinished(session.isFinished)
        #expect(saves.count == count && record.updatedAt == updated)
    }

    /// A restart that can't be saved is kept whole for the next save, and so is one that can.
    @Test func aFailedSaveIsTriedAgainEvenWhenNothingElseChanges() throws {
        var isFull = false
        let session = try GridPuzzleSession(record: record, context: container.mainContext, saver: { context in
            if isFull { throw CocoaError(.fileWriteOutOfSpace) }
            try context.save()
        })
        session.setMark(.yes, at: cell(0, 0, 1, 0))
        session.setClueState(.done, id: session.clues[0].id)
        isFull = true
        session.restart()
        #expect(session.saveError != nil)
        func stored() throws -> GridPuzzleSession {
            let context = ModelContext(container)
            return try GridPuzzleSession(record: try #require(try context.fetch(FetchDescriptor<PuzzleRecord>()).first), context: context)
        }
        let old = try stored()
        #expect(!old.work.marks.isEmpty && old.clues[0].state == .done, "none of it, rather than half")
        isFull = false
        session.setNotes(session.notes)
        #expect(session.saveError == nil)
        let new = try stored()
        #expect(new.work.marks.isEmpty && new.clues[0].state == .notDone)
    }

    /// As many steps as are kept, every tenth a slide, are all saved and can all be undone.
    @Test func aLongHistoryIsSavedWhole() throws {
        let puzzle = try OpenPuzzle(), session = try puzzle.open(), steps = GridWork.mostUndoSteps
        session.changeWork { work in
            for step in 0..<steps {
                let row = step / 10 % 5, column = step / 50 % 5
                if step % 10 == 9 {
                    let mark: CellMark = work.mark(at: cell(0, row, 2, 0)) == .no ? .blank : .no
                    work.setMarks(mark, at: (0..<5).map { cell(0, row, 2, $0) }, as: .crossOut)
                } else {
                    work.setMark([CellMark.no, .yes, .blank][step % 10 % 3], at: cell(0, row, 1, column))
                }
            }
        }
        #expect(session.work.undoStack.count == steps)
        var work = try JSONDecoder().decode(GridWork.self, from: puzzle.record.workData)
        #expect(work == session.work)
        while work.canUndo { work.undo() }
        #expect(work.marks.isEmpty && work.redoStack.count == steps)
    }

    @Test func theOldestStepLeavesTheHistoryAndItsMarkStays() {
        var work = GridWork()
        let first = cell(0, 0, 2, 0), other = cell(0, 0, 1, 0)
        work.setMark(.yes, at: first)
        for step in 0..<500 { work.setMark(step.isMultiple(of: 2) ? .no : .blank, at: other) }
        #expect(work.undoStack.count == 500)
        var undone = 0
        while work.canUndo { work.undo(); undone += 1 }
        #expect(undone == 500 && work.marks == [first: .yes])
    }

    /// A puzzle saved with more opens with all of them, and is cut to the latest at the next change.
    @Test func aLongerHistoryOpensAndIsCutAtTheNextChange() throws {
        var kept = GridWork()
        for step in 0..<500 { kept.setMark(step.isMultiple(of: 2) ? .no : .blank, at: cell(0, 0, 1, 0)) }
        var saved = try #require(try JSONSerialization.jsonObject(with: JSONEncoder().encode(kept)) as? [String: Any])
        let steps = try #require(saved["undoStack"] as? [Any])
        saved["undoStack"] = steps + steps
        var work = try JSONDecoder().decode(GridWork.self, from: JSONSerialization.data(withJSONObject: saved))
        #expect(work.undoStack.count == 1000)
        work.setMark(.yes, at: cell(0, 1, 1, 1))
        #expect(work.undoStack.count == 500 && work.undoStack.last?.squares.first?.to == .yes)
        #expect(work.marks == [cell(0, 1, 1, 1): .yes])
    }

    /// Marking reads no series, and a new icon there still shows at once.
    @Test func iconsAreWorkedOutAgainOnlyWhenTheyChange() throws {
        let store = PuzzleStore(context: container.mainContext)
        let category = session.definition.categories[0], name = category.items[0]
        let series = SeriesRecord(title: "Manor")
        func save(_ icon: ItemIcon) throws {
            var list = SeriesList(name: category.name, items: category.items)
            try list.changeItem(at: 0, to: name, icon: icon)
            series.listsData = try JSONEncoder().encode([list])
        }
        store.context.insert(series)
        let (star, moon) = (ItemIcon(symbol: "star.fill", color: .blue), ItemIcon(symbol: "moon.fill", color: .purple))
        let cache = PuzzleIconCache(), item = ItemRef(category: 0, item: 0)

        try save(star)
        #expect(cache.icons(of: session, in: series).own[item] == star)
        for index in 0..<4 {
            session.tap(cell(0, index, 1, index))
            _ = cache.icons(of: session, in: series)
        }
        #expect(cache.readings == 1)

        try save(moon)
        #expect(cache.icons(of: session, in: series).own[item] == moon, "an icon changed in the series")
        _ = session.changeItem(item, to: name, icon: star, values: [:], in: try series.series())
        #expect(cache.icons(of: session, in: series).own[item] == star, "one changed in this puzzle")
        #expect(cache.icons(of: session, in: nil).own[item] == star, "out of the series, its own stays")
        #expect(cache.readings == 4)
    }
}
