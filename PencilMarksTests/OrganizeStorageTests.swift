// Tests the store's actions on folders and tags, that each is saved whole,
// and that Undo puts back exactly what was there.

import Foundation
import SwiftData
import Testing
@testable import PencilMarks

@MainActor
struct OrganizeStorageTests {
    private let made: OrganizedLibrary
    private var store: PuzzleStore { made.store }

    init() throws { made = try OrganizedLibrary() }

    /// Does something, checks that it was saved and changed no `updatedAt`, takes it back and checks that all is as before.
    private func checkUndo(_ message: String, _ action: () throws -> OrganizeUndo?,
                           then check: (LibraryContents) throws -> Void) throws {
        let before = try made.saved()
        let undo = try #require(try action())
        #expect(undo.message == message)
        #expect(!made.container.mainContext.hasChanges)
        let after = try made.saved()
        #expect(after != before)
        #expect(Dictionary(uniqueKeysWithValues: after.puzzles.map { ($0.id, $0.updatedAt) })
            == Dictionary(uniqueKeysWithValues: before.puzzles.map { ($0.id, $0.updatedAt) }))
        try check(after)
        try store.undo(undo)
        let back = try made.saved()
        #expect(back.series == before.series && back.folders == before.folders && back.tags == before.tags)
        #expect(Set(back.puzzles) == Set(before.puzzles))
    }

    // MARK: Folders

    @Test func newFoldersGoLastWithATrimmedName() throws {
        let three = try store.makeFolder(named: "  Three ", in: made.manor.id)
        #expect(three.undo.message == "Added the folder Three.")
        #expect(try made.saved().folders(in: made.manor.id).map(\.title) == ["One", "Two", "Three"])
        try store.undo(three.undo)
        #expect(try made.saved().folders.count == 2)
    }

    @Test func folderNamesAreUniqueInTheirSeriesOnly() throws {
        let manor = made.manor.id
        func problem(_ name: String) -> String? {
            do { try store.makeFolder(named: name, in: manor); return nil } catch { return error.localizedDescription }
        }
        #expect(problem(" one ") == "Manor already has a folder called One.")
        #expect(problem("  ") == "The folder needs a name.")
        try store.archive(.init(folders: [made.two]))
        #expect(problem("TWO") == "Manor already has a folder called Two. It is in the Archive.")
        #expect(throws: OrganizeProblem.folderNameTaken(series: "Manor", folder: "Two", isArchived: true)) {
            try store.renameFolder(made.one, to: "two")
        }
        #expect(throws: OrganizeProblem.folderGone) { try store.renameFolder(UUID(), to: "Three") }
        let farm = try store.createSeries(named: "Farm")
        try store.makeFolder(named: "One", in: farm.id)
        #expect(try made.saved().folders.count == 3)
        #expect(try store.renameFolder(made.one, to: "One") == nil, "the same name is no change")
    }

    @Test func renamingAFolderCanChangeOnlyItsCapitals() throws {
        try checkUndo("Renamed One to ONE.", { try store.renameFolder(made.one, to: " ONE ") }, then: { #expect($0.folder(made.one)?.title == "ONE") })
    }

    @Test func renamingAPuzzle() throws {
        let puzzle = made.puzzles[0], old = puzzle.title
        try checkUndo("Renamed \(old) to The Long Night.", { try store.renamePuzzle(puzzle.id, to: " The Long Night ") }, then: { library in
            #expect(library.puzzles.first { $0.id == puzzle.id }?.title == "The Long Night")
        })
        #expect(try store.renamePuzzle(puzzle.id, to: old) == nil, "the same name is no change")
        #expect(throws: OrganizeProblem.missingPuzzleName) { try store.renamePuzzle(puzzle.id, to: "  ") }
        #expect(throws: OrganizeProblem.puzzleGone) { try store.renamePuzzle(UUID(), to: "Lost") }
        let first = try #require(try store.renamePuzzle(puzzle.id, to: "Second"))
        try store.renamePuzzle(puzzle.id, to: "Third")
        #expect(throws: OrganizeProblem.changedSince) { try store.undo(first) }
        #expect(try made.saved().puzzles.contains { $0.title == "Third" })
    }

    @Test func orderingKeepsArchivedFoldersInTheirPlaces() throws {
        let three = try store.makeFolder(named: "Three", in: made.manor.id).id
        try store.archive(.init(folders: [made.two]))
        try checkUndo("Changed the order of the folders.", { try store.orderFolders([three, three, UUID()], in: made.manor.id) }, then: {
            #expect($0.folders(in: made.manor.id).map(\.title) == ["Three", "Two", "One"])
        })
        #expect(try store.moveFolder(made.one, by: -1) == nil, "it is first already")
        try store.moveFolder(made.one, by: 1)
        #expect(try made.saved().openFolders(in: made.manor.id).map(\.title) == ["Three", "One"])
    }

    @Test func movingPuzzles() throws {
        try checkUndo("Moved 3 puzzles to Two.", { try store.movePuzzles(made.ids(1, 2, 3, 5), toFolder: made.two) }, then: {
            #expect($0.puzzles(inFolder: made.two).count == 4)
        })
        try checkUndo("Moved to “Not in a Folder”.", { try store.movePuzzles(made.ids(1), toFolder: nil) }, then: { _ in })
        #expect(try store.movePuzzles(made.ids(4), toFolder: nil) == nil)
        #expect(throws: OrganizeProblem.severalSeries) {
            try store.movePuzzles(made.ids(1).union([made.alone.id]), toFolder: made.two)
        }
        #expect(throws: OrganizeProblem.severalSeries) { try store.movePuzzles([made.alone.id], toFolder: made.two) }
        #expect(throws: OrganizeProblem.folderGone) { try store.movePuzzles(made.ids(1), toFolder: UUID()) }
    }

    @Test func aNewFolderCanTakePuzzlesInTheSameStep() throws {
        try checkUndo("Moved 2 puzzles to Three.", { try store.makeFolder(named: "Three", in: made.manor.id, with: made.ids(1, 4)).undo }, then: {
            #expect($0.folders.count == 3)
        })
    }

    @Test func deletingAFolderKeepsItsPuzzlesAndUndoPutsBackItsPlace() throws {
        try store.makeFolder(named: "Three", in: made.manor.id)
        try checkUndo("Deleted the folder One. Its 2 puzzles are now in “Not in a Folder”.", { try store.deleteFolder(made.one) }, then: {
            #expect($0.folders.map(\.title) == ["Two", "Three"])
            #expect($0.puzzles.count == 6 && $0.puzzles.count { $0.filing.folderID == nil } == 5)
        })
        #expect(try made.saved().folders.map(\.title) == ["One", "Two", "Three"])
        #expect(try store.deleteFolder(made.one) != nil)
        #expect(try store.deleteFolder(made.one) == nil, "a second tap does nothing")
    }

    @Test func aPuzzleLeavesItsFolderWithItsSeries() throws {
        let farm = try store.createSeries(named: "Farm")
        try store.add(made.puzzles[0], to: made.manor)
        #expect(made.puzzles[0].folderID == made.one, "it stayed in its series")
        try store.add(made.puzzles[0], to: farm)
        try store.removeFromSeries(made.puzzles[1])
        #expect(made.puzzles[0].folderID == nil && made.puzzles[1].folderID == nil)
    }

    @Test func aNewPuzzleGoesOnlyInAnOpenFolderOfItsSeries() throws {
        let farm = try store.createSeries(named: "Farm")
        let draft = OrganizedLibrary.draft("New")
        #expect(try store.createGridPuzzle(from: draft, in: made.manor, folderID: made.one).folderID == made.one)
        #expect(try store.createGridPuzzle(from: draft, in: farm, folderID: made.one).folderID == nil)
        #expect(try store.createGridPuzzle(from: draft, folderID: made.one).folderID == nil)
        try store.archive(.init(folders: [made.one]))
        #expect(try store.createGridPuzzle(from: draft, in: made.manor, folderID: made.one).folderID == nil, "it would be out of sight")
    }

    // MARK: Tags

    @Test func tagNamesAreUniqueInTheApp() throws {
        #expect { try store.makeTag(named: " HARD") } throws: { $0.localizedDescription == "You already have a tag called Hard." }
        #expect(throws: OrganizeProblem.missingTagName) { try store.makeTag(named: " ") }
        #expect(throws: OrganizeProblem.tagNameTaken("Cozy")) { try store.renameTag(made.hard, to: "cozy") }
        try checkUndo("Renamed Hard to Very hard.", { try store.renameTag(made.hard, to: "Very hard") }, then: { #expect($0.tag(made.hard)?.title == "Very hard") })
    }

    @Test func undoRestoresExactlyWhoHadATag() throws {
        try checkUndo("Added the tag Hard to 2 puzzles.", { try store.setTag(made.hard, isOn: true, for: made.ids(1, 2, 4)) }, then: {
            #expect($0.tagUses().map(\.allCount) == [1, 4])
        })
        try checkUndo("Removed the tag Hard from 2 puzzles.", { try store.setTag(made.hard, isOn: false, for: made.ids(1, 2, 3)) }, then: {
            #expect($0.tagUses().map(\.allCount) == [1, 0])
        })
        #expect(made.puzzles[2].tagIDs == [made.hard, made.cozy], "in the order they were given")
        #expect(try store.setTag(made.cozy, isOn: true, for: made.ids(3)) == nil)
    }

    @Test func deletingATagTakesItOffEveryPuzzle() throws {
        try checkUndo("Deleted the tag Hard. Its 2 puzzles are still there.", { try store.deleteTag(made.hard) }, then: {
            #expect($0.tags.map(\.title) == ["Cozy"])
            #expect($0.puzzles.allSatisfy { !$0.filing.tagIDs.contains(made.hard) })
        })
        try checkUndo("Added the tag Rainy.", { try store.makeTag(named: "Rainy", on: made.ids(1)).undo }, then: { #expect($0.tags.count == 3) })
    }

    // MARK: Undo that is no longer possible

    private func refusal(_ undo: OrganizeUndo?) throws -> String? {
        let undo = try #require(undo)
        let before = try made.saved()
        defer { #expect((try? made.saved()) == before && !made.container.mainContext.hasChanges, "nothing changes") }
        do { try store.undo(undo); return nil } catch { return error.localizedDescription }
    }

    @Test func undoSaysWhenANameIsUsedSince() throws {
        let undo = try store.deleteFolder(made.one)
        try store.makeFolder(named: "one", in: made.manor.id)
        #expect(try refusal(undo) == "This can't be undone. Manor already has a folder called one.")
        let tag = try store.deleteTag(made.hard)
        try store.makeTag(named: "Hard")
        #expect(try refusal(tag) == "This can't be undone. You already have a tag called Hard.")
        let renamed = try store.renameFolder(made.two, to: "Second")
        try store.makeFolder(named: "Two", in: made.manor.id)
        #expect(try refusal(renamed) == "This can't be undone. Manor already has a folder called Two.")
    }

    @Test func undoSaysWhenWhatItNeedsIsGoneOrChanged() throws {
        let moved = try store.movePuzzles(made.ids(1), toFolder: nil)
        try store.deleteFolder(made.one)
        #expect(try refusal(moved) == "This can't be undone. That folder has been deleted.")
        let untagged = try store.setTag(made.hard, isOn: false, for: made.ids(1, 3))
        try store.deleteTag(made.hard)
        #expect(try refusal(untagged) == "This can't be undone. That tag has been deleted.")
        let archived = try store.archive(.init(puzzles: made.ids(4, 5)))
        try store.deleteForever(.init(puzzles: made.ids(4)))
        #expect(try refusal(archived) == "This can't be undone. It has been changed since.")
        let three = try store.makeFolder(named: "Three", in: made.manor.id)
        try store.movePuzzles(made.ids(3), toFolder: three.id)
        #expect(try refusal(three.undo) == "This can't be undone. It has been changed since.", "it has a puzzle by now")
        let deleted = try store.deleteFolder(made.two)
        try store.deleteSeries(made.manor)
        #expect(try refusal(deleted) == "This can't be undone. That series has been deleted.")
    }

    @Test func anUndoWorksOnce() throws {
        let undo = try #require(try store.archive(.init(series: [made.manor.id])))
        try store.undo(undo)
        #expect(try refusal(undo) == "This can't be undone. It has been changed since.")
    }

    // MARK: A save that fails

    @Test func aFailedSaveChangesNothing() throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("organize-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        let url = folder.appendingPathComponent("a.store")
        do {
            let container = try ModelContainer(for: PuzzleStore.schema, configurations: ModelConfiguration(schema: PuzzleStore.schema, url: url))
            let store = PuzzleStore(context: container.mainContext)
            let series = try store.createSeries(named: "Manor")
            try store.createGridPuzzle(from: OrganizedLibrary.draft("Manor 1"), in: series)
            try store.makeFolder(named: "One", in: series.id)
            try store.makeTag(named: "Hard")
        }
        let config = ModelConfiguration(schema: PuzzleStore.schema, url: url, allowsSave: false)
        let container = try ModelContainer(for: PuzzleStore.schema, configurations: config)
        let store = PuzzleStore(context: container.mainContext)
        let before = try store.libraryContents()
        let folderID = try #require(before.folders.first).id, tag = try #require(before.tags.first).id
        let puzzles = Set(before.puzzles.map(\.id)), series = Set(before.series.map(\.id))
        let actions: [() throws -> Void] = [
            { try store.movePuzzles(puzzles, toFolder: folderID) }, { try store.setTag(tag, isOn: true, for: puzzles) },
            { try store.archive(.init(series: series, folders: [folderID], puzzles: puzzles)) },
            { try store.deleteFolder(folderID) }, { try store.makeTag(named: "New", on: puzzles) },
            { try store.deleteForever(.init(series: series)) }
        ]
        for action in actions {
            #expect(throws: (any Error).self) { try action() }
            #expect(!container.mainContext.hasChanges)
            #expect(try store.libraryContents() == before)
        }
    }
}
