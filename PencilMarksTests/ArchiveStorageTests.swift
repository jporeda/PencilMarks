// Tests archiving, bringing back and deleting forever in the store, and
// that everything else in the app leaves archived things out or counts them as it should.

import Foundation
import SwiftData
import Testing
@testable import PencilMarks

@MainActor
struct ArchiveStorageTests {
    private let made: OrganizedLibrary
    private var store: PuzzleStore { made.store }

    init() throws { made = try OrganizedLibrary() }

    @Test func archivingASeriesChangesOnlyItsOwnDate() throws {
        try store.archive(.init(puzzles: made.ids(1)))
        let before = try made.saved()
        let undo = try #require(try store.archive(.init(series: [made.manor.id])))
        #expect(undo.message == "Manor is in the Archive.")
        let archived = try made.saved()
        #expect(archived.folders == before.folders && Set(archived.puzzles) == Set(before.puzzles))
        #expect(archived.openSeries.isEmpty && archived.openPuzzles.map(\.title) == ["Alone"])
        #expect(ArchivePage(archived).summary == "1 series", "what is inside is not listed again")
        #expect(try store.bringBack(.init(series: [made.manor.id]))?.message == "Back on the home screen.")
        #expect(try made.saved().series == before.series)
        #expect(ArchivePage(try made.saved()).puzzles.map(\.title) == ["Manor 1"], "archived before, so still archived")
        #expect(try store.archive(.init(puzzles: made.ids(1))) == nil, "it keeps its date")
        #expect(throws: OrganizeProblem.self) { try store.undo(undo) }
    }

    @Test func archivingFoldersAndPuzzlesIsUndone() throws {
        let before = try made.saved()
        let folder = try #require(try store.archive(.init(folders: [made.one])))
        #expect(folder.message == "One and its 2 puzzles are in the Archive.")
        #expect(try made.saved().openPuzzles.count == 4)
        try store.undo(folder)
        let several = try #require(try store.archive(.init(puzzles: made.ids(1, 3, 5))))
        #expect(several.message == "3 puzzles are in the Archive.")
        try store.undo(several)
        #expect(try store.archive(.init(puzzles: made.ids(4)))?.message == "Manor 4 is in the Archive.")
        try store.bringBack(.init(puzzles: made.ids(4)))
        let after = try made.saved()
        #expect(after.folders == before.folders && Set(after.puzzles) == Set(before.puzzles))
    }

    @Test func aPuzzleComesBackWhereItWasOrSaysItIsInNoFolder() throws {
        func entry() throws -> ArchiveEntry? { ArchivePage(try made.saved()).puzzles.first }
        try store.archive(.init(puzzles: made.ids(1)))
        #expect(try entry()?.detail == "From Manor, One")
        #expect(try entry()?.backText == "Back in Manor, One")
        #expect(try store.bringBack(.init(puzzles: made.ids(1)))?.message == "Back in Manor, One.")
        #expect(made.puzzles[0].folderID == made.one)

        try store.archive(.init(puzzles: made.ids(1)))
        // Its folder is gone, as after an earlier version or a damaged store.
        made.puzzles[0].folderID = UUID()
        try container.mainContext.save()
        #expect(try entry()?.detail == "From Manor")
        #expect(try entry()?.backText == "Back in Manor, Not in a Folder")
        let before = try made.saved()
        let undo = try #require(try store.bringBack(.init(puzzles: made.ids(1))))
        #expect(made.puzzles[0].folderID == nil)
        try store.undo(undo)
        #expect(Set(try made.saved().puzzles) == Set(before.puzzles))
    }

    private var container: ModelContainer { made.container }

    @Test func aPuzzleOfAnArchivedFolderComesBackInNoneUnlessTheFolderComesToo() throws {
        try store.archive(.init(folders: [made.one], puzzles: made.ids(1, 2)))
        try store.bringBack(.init(puzzles: made.ids(1)))
        #expect(made.puzzles[0].folderID == nil)
        #expect(try made.saved().openPuzzles.contains { $0.title == "Manor 1" })
        #expect(try store.bringBack(.init(folders: [made.one], puzzles: made.ids(2)))?.message == "Brought back 1 folder and 1 puzzle.")
        #expect(made.puzzles[1].folderID == made.one)
        try store.archive(.init(puzzles: [made.alone.id]))
        #expect(try store.bringBack(.init(puzzles: [made.alone.id]))?.message == "Back on the home screen.")
    }

    // MARK: Deleting

    @Test func deletingASeriesTakesAllThatBelongsToIt() throws {
        let farm = try store.createSeries(named: "Farm")
        let cow = try store.createGridPuzzle(from: OrganizedLibrary.draft("Cow"), in: farm)
        try store.makeFolder(named: "Barn", in: farm.id)
        try store.archive(.init(folders: [made.one], puzzles: made.ids(1, 5)))
        let question = try #require(try store.deleteQuestion(about: .init(series: [made.manor.id])))
        #expect(question.title == "Delete “Manor”?")
        #expect(question.text == "This deletes the series, its 5 puzzles and your work on them, its 2 folders and its 3 categories, "
            + "including 1 folder and 3 puzzles in the Archive. Your tags stay. You can't undo this.\n"
            + "Archive puts it away and keeps everything.")

        try store.deleteSeries(made.manor)
        let left = try made.saved()
        #expect(left.series.map(\.title) == ["Farm"] && left.folders.map(\.title) == ["Barn"])
        #expect(Set(left.puzzles.map(\.id)) == [cow.id, made.alone.id])
        #expect(left.tags.map(\.title) == ["Cozy", "Hard"])
        #expect(ArchivePage(left).summary == "Nothing archived")
    }

    @Test func deletingAnArchivedFolderTakesItsPuzzles() throws {
        #expect(throws: OrganizeProblem.folderNotArchived("One")) { try store.deleteForever(.init(folders: [made.one])) }
        #expect(try made.saved().puzzles.count == 6)
        try store.archive(.init(folders: [made.one]))
        #expect(try store.deleteQuestion(about: .init(folders: [made.one]))
            == DeleteQuestion(about: .init(folders: [made.one]), in: made.saved()))
        try store.deleteForever(.init(folders: [made.one]))
        try store.deleteForever(.init(folders: [made.one]))
        let left = try made.saved()
        #expect(left.folders.map(\.title) == ["Two"] && left.puzzles.count == 4)
        #expect(try store.deleteQuestion(about: .init(folders: [made.one])) == nil, "it is gone")
    }

    @Test func aSeriesThatCantBeReadIsArchivedAndDeleted() throws {
        made.manor.listsData = Data("damaged".utf8)
        try container.mainContext.save()
        #expect(try store.archive(.init(series: [made.manor.id])) != nil)
        #expect(try store.deleteQuestion(about: .init(series: [made.manor.id]))?.text
            == "This deletes the series, its 5 puzzles and your work on them and its 2 folders. Your tags stay. You can't undo this.")
        try store.deleteForever(.init(series: [made.manor.id]))
        #expect(try made.saved().puzzles.map(\.title) == ["Alone"])
    }

    @Test func workOnAPuzzleDeletedWithItsSeriesIsRefusedNotLostSilently() throws {
        let session = try GridPuzzleSession(record: made.puzzles[0], context: container.mainContext)
        try store.deleteSeries(made.manor)
        session.setNotes("too late")
        #expect(session.saveError?.contains("deleted") == true)
        #expect(try made.saved().puzzles.map(\.title) == ["Alone"])
    }

    @Test func anArchivedPuzzleIsPlayedAndStaysArchived() throws {
        try store.archive(.init(series: [made.manor.id], puzzles: made.ids(1)))
        let session = try GridPuzzleSession(record: made.puzzles[0], context: container.mainContext)
        session.setNotes("still here")
        #expect(session.saveError == nil)
        let saved = try #require(try made.saved().puzzles.first { $0.title == "Manor 1" })
        #expect(saved.filing.archivedAt != nil && saved.updatedAt > Date(timeIntervalSince1970: 1000))
    }

    // MARK: The rest of the app

    @Test func archivedSeriesKeepTheirNamesAndLeaveThePickers() throws {
        try store.archive(.init(series: [made.manor.id]))
        #expect(try store.openSeries().isEmpty && store.allSeries().count == 1)
        #expect { try store.createSeries(named: "manor") } throws: {
            $0.localizedDescription == "Another series already has that name. It is in the Archive."
        }
        var setup = SetupSeries(all: [])
        setup.archivedNames = ["Manor"]
        setup.choice = .new
        setup.newName = " MANOR"
        #expect(setup.problem == .duplicateArchivedSeriesName)
    }

    @Test func aNewNameCountsArchivedPuzzles() throws {
        try store.archive(.init(folders: [made.two], puzzles: made.ids(5)))
        let puzzle = GeneratedPuzzle(draft: OrganizedLibrary.draft("x"), clues: [],
                                     grade: PuzzleGrade(level: .easy, rereadSteps: 0, combineSteps: 0), matchesRequest: true, attempts: 1, themeID: "")
        #expect(try store.createMadePuzzle(from: puzzle, in: made.manor, folderID: made.one).title == "Manor 6")
        #expect(try made.saved().puzzles.first { $0.title == "Manor 6" }?.filing.folderID == made.one)
    }

    @Test func importIntoAnArchivedSeriesUpdatesItAndSaysSo() async throws {
        try store.archive(.init(series: [made.manor.id]))
        let file = TransferFile(name: "Manor.csv", data: Data("Category,Item\nPeople,Dot\n".utf8))
        let plan = try await store.plan(for: [file])
        #expect(plan.lines.map(\.detail) == ["1 new item. Manor is in the Archive."])
        try store.save(plan)
        #expect(try made.manor.series().list(named: "People")?.items == ["Ada", "Ben", "Cy", "Dot"])
        #expect(made.manor.archivedAt != nil)
    }

    @Test func exportHasArchivedPuzzlesToo() async throws {
        try store.archive(.init(series: [made.manor.id], puzzles: made.ids(1).union([made.alone.id])))
        let copy = try PuzzleStore.makeContainer(inMemory: true)
        let other = PuzzleStore(context: copy.mainContext)
        for choice in [ExportChoice.series(made.manor.id), .randomPuzzles] {
            try other.save(try await other.plan(for: try await store.export(choice)))
        }
        #expect(try other.libraryContents().openPuzzles.count == 6, "nothing is archived in a file")
    }
}
