// Every change to an open puzzle is saved, and damaged or newer data is refused.

import Foundation
import SwiftData
import SwiftUI
import Testing
@testable import PencilMarks

private let cell = TestGrid.cell

/// Everything a session holds that must still be there after reopening.
private struct Snapshot: Equatable {
    var title: String
    var definition: GridDefinition
    var work: GridWork
    var help: HelpSettings
    var clues: [Clue]
    var notes: String
    var isFinished: Bool
    var place: PuzzlePlace
    var itemEdits: PuzzleItemEdits
    var cells: [CellAddress: EffectiveMark]

    @MainActor init(_ session: GridPuzzleSession) {
        title = session.title
        definition = session.definition
        work = session.work
        help = session.help
        clues = session.clues
        notes = session.notes
        isFinished = session.isFinished
        place = session.place
        itemEdits = session.itemEdits
        cells = session.evaluation.cells
    }
}

enum SessionChange: CaseIterable, Sendable {
    case set, undo, redo, restart, help, clueNote, clueText
    case addClue, deleteClue, moveClues, notes, finished, rename, names, item
    case tap, slide, clueState, openSection, readClue, addStatement, truth

    @MainActor func apply(to session: GridPuzzleSession) {
        let id = session.clues[0].id
        switch self {
        case .set: session.setMark(.yes, at: cell(0, 2, 1, 2))
        case .undo: session.undo()
        case .redo: session.redo()
        case .restart: session.restart()
        case .help: session.setHelp(HelpSettings(flagMistakes: true, carryMatches: true))
        case .clueNote: session.setClueNote("note", id: id)
        case .clueText: session.setClueText("new words", id: id)
        case .addClue: session.addClue(text: "  another  ")
        case .deleteClue: session.deleteClue(id: id)
        case .moveClues: session.moveClues(fromOffsets: [0], toOffset: 2)
        case .notes: session.setNotes("new notes")
        case .finished: session.setFinished(false)
        case .rename: session.rename(to: " Renamed ")
        case .names:
            var draft = PuzzleDraft(title: session.title, definition: session.definition)
            draft.categories[1].items[2] = " Scullery "
            session.setNames(from: draft)
        case .item:
            _ = session.changeItem(ItemRef(category: 0, item: 0), to: "Zed", icon: ItemIcon(symbol: ItemIcon.letterSymbol, color: .purple),
                                   values: [:], in: nil)
        case .tap: session.tap(cell(0, 2, 1, 2))
        case .slide: session.slide(over: [cell(0, 2, 1, 2), cell(0, 2, 1, 3)])
        case .clueState: session.setClueState(.partlyDone, id: id)
        case .openSection: session.stepSection(by: 1)
        case .readClue: session.read(session.clues[2].id)
        case .addStatement: session.addClue(text: "Statement: Cy: I sang.")
        case .truth:
            session.asOneSave {
                session.addClue(text: "Statement: Cy: I sang.")
                if let last = session.clues.last { session.setTruth(.isFalse, id: last.id) }
            }
        }
    }
}

@MainActor
struct StorageSessionTests {
    private let container: ModelContainer
    private let record: PuzzleRecord

    init() throws {
        container = try PuzzleStore.makeContainer(inMemory: true)
        record = try PuzzleStore(context: container.mainContext).addSamplePuzzle()
    }

    private func open() throws -> GridPuzzleSession {
        try GridPuzzleSession(record: record, context: container.mainContext)
    }

    /// Reads through a new context, which sees only what was really saved.
    private func reopened() throws -> Snapshot {
        let context = ModelContext(container)
        let saved = try #require(try context.fetch(FetchDescriptor<PuzzleRecord>()).first)
        return Snapshot(try GridPuzzleSession(record: saved, context: context))
    }

    @Test(arguments: SessionChange.allCases)
    func everyChangeIsSaved(change: SessionChange) throws {
        let session = try open()
        session.setMark(.yes, at: cell(0, 0, 1, 0))
        session.setMark(.no, at: cell(0, 3, 1, 3))
        session.undo()
        session.setClueState(.done, id: session.clues[0].id)
        session.setFinished(true)
        let before = Snapshot(session)

        change.apply(to: session)

        #expect(Snapshot(session) != before, "the change did nothing")
        #expect(try reopened() == Snapshot(session))
        #expect(session.saveError == nil)
    }

    /// A new property on the session fails here until it is saved and added
    /// to `Snapshot` and `SessionChange` (or listed as not stored).
    @Test func everySessionPropertyIsAccountedFor() throws {
        let labels = Set(Mirror(reflecting: try open()).children.compactMap(\.label))
        let saved: Set = ["_title", "_definition", "_work", "_help", "_clues", "_notes", "_isFinished",
                          "_place", "_itemEdits"]
        let notSaved: Set = ["_lock", "_isHighlighting", "record", "context", "_evaluation", "_saveError", "slideTip", "now", "saver",
                             "made", "_tool", "_status", "_check", "_hint", "_flagged", "_subjects",
                             "answerKey", "checkRun", "deletedClue", "seen",
                             "written", "isSaveDue", "isPlaceDue", "saveDepth", "hasUnsavedChanges",
                             "_$observationRegistrar"]
        #expect(labels == saved.union(notSaved))
    }

    /// The same for stored fields: each is set on creation, by `PuzzleParts.write(to:over:)` or the session's save, or
    /// by `PuzzleStore` when the puzzle joins or leaves a series or is organized.
    @Test func everyRecordFieldIsAccountedFor() throws {
        let entity = try #require(PuzzleStore.schema.entities.first { $0.name == "PuzzleRecord" })
        let writtenBySave: Set = ["title", "updatedAt", "isFinished", "notes", "cluesData", "statementsData", "itemEditsData",
                                  "workData", "helpData", "definitionData", "placeData"]
        let setOnCreation: Set = ["id", "kindRaw", "createdAt", "summary", "madeCluesData"]
        let setByTheStore: Set = ["seriesID", "folderID", "tagIDs", "archivedAt"]
        // Only a newer version of the app sets it; this one reads it.
        let neverWritten: Set = ["formatVersion"]
        #expect(Set(entity.attributes.map(\.name)) == writtenBySave.union(setOnCreation).union(setByTheStore).union(neverWritten))
    }

    @Test func turningHelpOffLeavesExactlyThePersonsMarks() throws {
        let session = try open()
        session.setMark(.yes, at: cell(0, 0, 1, 0))
        session.setMark(.no, at: cell(2, 1, 3, 1))
        let own = session.evaluation.cells
        for help in everyHelpSetting {
            session.setHelp(help)
            #expect(session.work.marks == own.mapValues(\.mark))
        }
        session.setHelp(HelpSettings.none)
        #expect(session.evaluation.cells == own)
        #expect(session.evaluation.conflicts.isEmpty)
    }

    @Test func blankTitlesAndCluesAreIgnored() throws {
        let session = try open()
        let before = Snapshot(session)
        session.rename(to: " \n ")
        session.addClue(text: "   ")
        session.setClueNote("x", id: UUID())
        #expect(Snapshot(session) == before)
    }

    @Test func movingCluesMatchesSwiftUIForEveryMove() throws {
        let session = try open()
        let count = session.clues.count
        for source in [IndexSet(integer: 0), IndexSet(integer: count - 1), [1, 2], [0, 3, 5]] {
            for destination in 0...count {
                var expected = session.clues
                expected.move(fromOffsets: source, toOffset: destination)
                session.moveClues(fromOffsets: source, toOffset: destination)
                #expect(session.clues == expected, "\(Array(source)) to \(destination)")
            }
        }
    }

    @Test func aPuzzleFromANewerVersionIsRefusedInWords() throws {
        record.kindRaw = "crossword"
        #expect(record.kind == nil)
        let error = #expect(throws: PuzzleStoreError.self) { try open() }
        #expect(error?.localizedDescription == "This puzzle was made by a newer version of Pencil Marks.")
    }

    @Test(arguments: [\PuzzleRecord.definitionData, \.workData, \.helpData, \.cluesData])
    func damagedDataIsRefusedInWords(field: ReferenceWritableKeyPath<PuzzleRecord, Data>) throws {
        for damage in [Data(), Data("{\"nonsense\":".utf8), Data("17".utf8)] {
            let good = record[keyPath: field]
            record[keyPath: field] = damage
            let error = #expect(throws: PuzzleStoreError.self) { try open() }
            #expect(error?.localizedDescription == "This puzzle's saved data couldn't be read.")
            record[keyPath: field] = good
        }
        _ = try open()
    }

    /// Data as version 1 wrote it. If this fails, saved puzzles would no
    /// longer open: new fields need a default when they are read.
    @Test func versionOneDataStillOpens() throws {
        let id = "00000000-0000-0000-0000-000000000001"
        let square = #"{"a":{"category":0,"item":0},"b":{"category":1,"item":0}}"#
        record.definitionData = Data("""
        {"categories":[{"id":"\(id)","name":"A","items":["a","b","c"]},
        {"id":"\(id)","name":"B","items":["d","e","f"]},{"id":"\(id)","name":"C","items":["g","h","i"]}]}
        """.utf8)
        record.workData = Data("""
        {"marks":[\(square),"yes"],"undoStack":[{"address":\(square),"from":"blank","to":"yes"}],"redoStack":[]}
        """.utf8)
        record.helpData = Data(#"{"fillCrosses":true,"flagMistakes":false,"carryMatches":false}"#.utf8)
        record.cluesData = Data("""
        [{"id":"\(id)","text":"t","isDone":true,"isHighlighted":false,"note":"n"}]
        """.utf8)
        let session = try open()
        #expect(session.mark(at: cell(0, 0, 1, 0)).mark == .yes)
        #expect(session.mark(at: cell(0, 0, 1, 1)).mark == .no)
        #expect(session.clues.first?.note == "n")
        #expect(session.canUndo)
    }

    @Test func deletingOnePuzzleLeavesTheOthers() throws {
        let store = PuzzleStore(context: container.mainContext)
        let other = try store.addSamplePuzzle()
        try store.delete(record)
        let left = try ModelContext(container).fetch(FetchDescriptor<PuzzleRecord>())
        #expect(left.map(\.id) == [other.id])
    }

    @Test func undoWithNothingToUndoDoesNotCountAsAChange() throws {
        record.updatedAt = .distantPast
        try open().undo()
        #expect(record.updatedAt == .distantPast)
    }

    @Test func editingADeletedPuzzleSaysItWasNotSaved() throws {
        let session = try open()
        try PuzzleStore(context: container.mainContext).delete(record)
        session.setMark(.no, at: cell(0, 0, 1, 0))
        #expect(session.saveError != nil)
    }

    /// A save that fails is told again each time, and the next one that works writes all of it.
    @Test func whatCouldNotBeSavedGoesWithTheNextSave() throws {
        var isFull = true
        let session = try GridPuzzleSession(record: record, context: container.mainContext, saver: { context in
            if isFull { throw CocoaError(.fileWriteOutOfSpace) }
            try context.save()
        })
        session.setNotes("first")
        #expect(session.saveError != nil)
        session.acknowledgeSaveError()
        #expect(session.saveError == nil)
        session.setMark(.no, at: cell(0, 0, 1, 0))
        #expect(session.saveError != nil, "a second failure is told too")

        isFull = false
        session.setMark(.no, at: cell(0, 1, 1, 1))
        #expect(session.saveError == nil)
        let id = record.id
        let saved = try #require(try ModelContext(container).fetch(FetchDescriptor<PuzzleRecord>(predicate: #Predicate { $0.id == id })).first)
        let reopened = try GridPuzzleSession(record: saved, context: try #require(saved.modelContext))
        #expect(reopened.notes == "first")
        #expect(reopened.work.marks == session.work.marks)
    }

    /// Closing the app forgets the open puzzle, so the next start is on the title screen.
    @Test func closingTheAppForgetsTheOpenPuzzle() throws {
        let name = "closing-\(UUID().uuidString)"
        let settings = try #require(UserDefaults(suiteName: name))
        defer { settings.removePersistentDomain(forName: name) }
        settings.set(record.id.uuidString, forKey: AppCloseWatcher.openPuzzleKey)
        let watcher = AppCloseWatcher()
        watcher.settings = settings
        watcher.applicationWillTerminate(.shared)
        #expect(settings.string(forKey: AppCloseWatcher.openPuzzleKey) == nil)
    }
}
