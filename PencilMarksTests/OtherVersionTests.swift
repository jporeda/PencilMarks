// What another device or a newer version of the app saved is never written
// over: an open puzzle whose incoming change can't be read stops saving, and
// a puzzle or series marked with a newer format can only be looked at.

import Foundation
import SwiftData
import Testing
@testable import PencilMarks

private let cell = TestGrid.cell

@MainActor
struct OtherVersionTests {
    private let container: ModelContainer
    private let record: PuzzleRecord
    private let other: OtherDevice
    private var store: PuzzleStore { PuzzleStore(context: container.mainContext) }

    init() throws {
        container = try PuzzleStore.makeContainer(inMemory: true)
        record = try PuzzleStore(context: container.mainContext).addSamplePuzzle()
        other = OtherDevice(container)
    }

    /// The puzzle open here, with enough done that every `SessionChange` would change something.
    private func openWithWork() throws -> GridPuzzleSession {
        let session = try GridPuzzleSession(record: record, context: container.mainContext)
        session.setMark(.yes, at: cell(0, 0, 1, 0))
        session.setMark(.no, at: cell(0, 3, 1, 3))
        session.undo()
        session.setClueState(.done, id: session.clues[0].id)
        session.setFinished(true)
        return session
    }

    private func unreadableChangeArrives() async throws {
        try other.writeUnreadable(record.id)
        try await other.arrive(at: record) { (try? JSONDecoder().decode(GridWork.self, from: $0.workData)) == nil }
    }

    /// Looking around is still allowed, and changes only where the person is.
    private func expectNothingChanged(by change: SessionChange, in session: GridPuzzleSession, locking: Bool = false) throws {
        let before = SessionFields.all(of: session)
        let saved = try RecordFields.saved(record.id, in: container)
        change.apply(to: session)
        let after = SessionFields.all(of: session)
        let changed = Set(before.keys).union(after.keys).filter { before[$0] != after[$0] }
        let isLooking = change == .openSection || change == .readClue
        #expect(changed == (isLooking ? ["_place"] : locking ? ["_lock"] : []), "\(change)")
        #expect(try RecordFields.saved(record.id, in: container) == saved, "\(change) was written")
        #expect(!container.mainContext.hasChanges, "\(change) is waiting to be written")
        #expect(session.saveError == nil)
    }

    // MARK: A change that can't be read

    @Test(arguments: SessionChange.allCases)
    func afterAChangeThatCannotBeReadNothingIsChangedOrSaved(change: SessionChange) async throws {
        let here = try openWithWork()
        let marks = here.work.marks
        try await unreadableChangeArrives()
        here.takeChangesFromOtherDevices()
        #expect(here.lock == .unreadableChange)
        #expect(here.work.marks == marks, "the marks made here still show")
        try expectNothingChanged(by: change, in: here)
    }

    /// The tap can come before the screen has heard of the change.
    @Test(arguments: [SessionChange.tap, .notes, .rename, .clueState])
    func aChangeMadeBeforeTheNewsIsRefusedToo(change: SessionChange) async throws {
        let here = try openWithWork()
        try await unreadableChangeArrives()
        try expectNothingChanged(by: change, in: here, locking: true)
        #expect(here.lock == .unreadableChange)
    }

    @Test func aLaterChangeThatCanBeReadIsShownAndThePuzzleCanBeChangedAgain() async throws {
        let here = try openWithWork()
        let good = record.workData
        try await unreadableChangeArrives()
        here.takeChangesFromOtherDevices()
        let there = try other.puzzle(record.id)
        there.workData = good
        there.notes = "mended there"
        there.updatedAt = Date().addingTimeInterval(180)
        try other.context.save()
        try await other.arrive(at: record) { $0.notes == "mended there" }
        here.takeChangesFromOtherDevices()
        #expect(here.lock == nil && here.notes == "mended there")
        here.setMark(.no, at: cell(0, 1, 1, 1))
        #expect(try other.session(record.id).work.marks[cell(0, 1, 1, 1)] == .no)
    }

    // MARK: A newer version

    @Test func whatThisVersionSavesIsNotFromANewerOne() throws {
        let series = try store.createSeries(named: "Manor")
        #expect(!record.isFromNewerVersion && !series.isFromNewerVersion)
        #expect(try GridPuzzleSession(record: record, context: container.mainContext).lock == nil)
        #expect(!StoredFormat.isNewer(nil) && !StoredFormat.isNewer(StoredFormat.current))
        #expect(StoredFormat.isNewer(StoredFormat.current + 1))
    }

    @Test(arguments: SessionChange.allCases)
    func aPuzzleFromANewerVersionOpensAndIsNeverWritten(change: SessionChange) async throws {
        _ = try openWithWork()
        try other.markNewer(record.id)
        try await other.arrive(at: record) { $0.isFromNewerVersion }
        let session = try GridPuzzleSession(record: record, context: container.mainContext)
        #expect(session.lock == .newerVersion)
        #expect(session.work.marks.count == 1, "it shows what was saved")
        try expectNothingChanged(by: change, in: session)
    }

    @Test func aNewerVersionsChangeToAnOpenPuzzleIsShownAndStopsChangesHere() async throws {
        let here = try openWithWork()
        let there = try other.session(record.id)
        there.setNotes("from the newer app")
        try other.markNewer(record.id)
        try await other.arrive(at: record) { $0.isFromNewerVersion && $0.notes == "from the newer app" }
        here.takeChangesFromOtherDevices()
        #expect(here.lock == .newerVersion && here.notes == "from the newer app")
        try expectNothingChanged(by: .notes, in: here)
    }

    @Test func aNewerVersionsChangeThatCannotBeReadSaysToUpdate() async throws {
        let here = try openWithWork()
        try other.markNewer(record.id)
        try await unreadableChangeArrives()
        here.takeChangesFromOtherDevices()
        #expect(here.lock == .newerVersion)
        #expect(throws: PuzzleStoreError.self) { try GridPuzzleSession(record: record, context: container.mainContext) }
        do {
            _ = try GridPuzzleSession(record: record, context: container.mainContext)
        } catch {
            #expect(error.localizedDescription == StoredFormat.cannotOpenMessage)
        }
    }

    @Test func aPuzzleFromANewerVersionKeepsItsSeriesButCanBeOrganizedAndDeleted() async throws {
        let manor = try store.createSeries(named: "Manor"), attic = try store.createSeries(named: "Attic")
        try store.add(record, to: manor)
        try other.markNewer(record.id)
        try await other.arrive(at: record) { $0.isFromNewerVersion }
        let saved = try RecordFields.saved(record.id, in: container)
        let lists = try RecordFields.savedSeries(attic.id, in: container)

        #expect(throws: PuzzleStoreError.self) { try store.add(record, to: attic) }
        #expect(throws: PuzzleStoreError.self) { try store.removeFromSeries(record) }
        #expect(try RecordFields.saved(record.id, in: container) == saved)
        #expect(try RecordFields.savedSeries(attic.id, in: container) == lists)
        #expect(!container.mainContext.hasChanges)

        let folder = try store.makeFolder(named: "One", in: manor.id, with: [record.id])
        try store.makeTag(named: "Hard", on: [record.id])
        try store.archive(.init(puzzles: [record.id]))
        let organized = try RecordFields.saved(record.id, in: container)
        #expect(organized["folderID"] == AnyHashable(folder.id as UUID?))
        #expect(Set(organized.keys.filter { organized[$0] != saved[$0] }) == RecordFields.organizing,
                "organizing writes only the organizing fields")
        try store.delete(record)
        #expect(try store.libraryContents().puzzles.isEmpty)
    }

    // MARK: A series from a newer version

    private func newerSeries() async throws -> SeriesRecord {
        let series = try store.createSeries(named: "Manor", lists: [
            SeriesList(name: "Suspect", items: ["Miss Scarlet", "Colonel Mustard"]),
        ])
        try await other.markNewer(series)
        return series
    }

    private func expectRefused(_ series: SeriesRecord, _ change: () throws -> Void) throws {
        let saved = try RecordFields.savedSeries(series.id, in: container)
        do {
            try change()
            Issue.record("the series was changed")
        } catch {
            #expect(error.localizedDescription == StoredFormat.seriesMessage)
        }
        #expect(try RecordFields.savedSeries(series.id, in: container) == saved)
        #expect(!container.mainContext.hasChanges)
    }

    @Test func aSeriesFromANewerVersionIsNotEdited() async throws {
        let series = try await newerSeries()
        var edited = try series.series()
        try edited.rename(to: "Mansion")
        try expectRefused(series) { try store.updateSeries(series, to: edited) }
        try expectRefused(series) { try store.renameSeries(series, to: "Mansion") }
        // A puzzle with names the series doesn't have would add them.
        try expectRefused(series) { try store.add(record, to: series) }
        try expectRefused(series) { try store.createGridPuzzle(from: SamplePuzzle.draft, in: series) }
        #expect(try store.libraryContents().puzzles.count == 1, "no puzzle is left behind")
    }

    @Test func anImportLeavesASeriesFromANewerVersionAlone() async throws {
        let series = try await newerSeries()
        let plan = try await store.plan(for: [TransferFile(name: "Manor.csv", data: Data("Category,Item\nSuspect,Mrs White\n".utf8))])
        try expectRefused(series) { try store.save(plan) }
    }

    @Test func namesEditedInAPuzzleDoNotReachASeriesFromANewerVersion() async throws {
        let series = try store.createSeries(named: "Manor")
        try store.add(record, to: series)
        try await other.markNewer(series)
        let saved = try RecordFields.savedSeries(series.id, in: container)
        let session = try GridPuzzleSession(record: record, context: container.mainContext)
        var draft = PuzzleDraft(title: session.title, definition: session.definition)
        draft.categories[1].items[2] = "Scullery"
        #expect(session.setNames(from: draft))
        #expect(session.saveError == nil, "nothing is said, as the series has no part in it")
        #expect(try RecordFields.savedSeries(series.id, in: container) == saved)
        #expect(try other.session(record.id).definition.categories[1].items[2] == "Scullery", "the puzzle's own names are saved")
    }

    // MARK: Nothing forgotten

    @Test func everyStoredFieldIsCompared() throws {
        #expect(Set(RecordFields.puzzle.keys) == (try RecordFields.names(of: "PuzzleRecord")))
        #expect(Set(RecordFields.series.keys) == (try RecordFields.names(of: "SeriesRecord")))
    }
}
