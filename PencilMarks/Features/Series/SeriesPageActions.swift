// What each choice on a series' page does. One action is one save, and
// most leave an Undo for the bar.

import SwiftData
import SwiftUI

extension SeriesDetailScreen {
    func perform(_ action: SeriesPageAction) {
        switch action {
        case .open(let id): openPlace(.puzzle(id, clue: nil, notes: false))
        case .more(let id): organizing = OrganizedPuzzle(id: id)
        case .rename(let id, let old): naming = .init(kind: .renamePuzzle(id, from: old))
        case .archive(let id): run { try $0.archive(LibrarySelection(puzzles: [id])) }
        case .delete(let id): pendingDeletion = LibrarySelection(puzzles: [id])
        case .newPuzzle(let folder): startPuzzle(in: folder)
        case .renameFolder(let id): naming = .init(kind: .renameFolder(id))
        case .changeOrder: isOrdering = true
        case .moveFolder(let id, let places): run { try $0.moveFolder(id, by: places) }
        case .archiveFolder(let id):
            // It may be listed only because the person came from the Archive.
            archivedFolderID = nil
            run { try $0.archive(LibrarySelection(folders: [id])) }
        case .bringBackFolder(let id): bringBack(LibrarySelection(folders: [id]))
        case .deleteFolder(let id): deleteFolder(id)
        case .showAll: chosenTags = []
        }
    }

    /// Runs an action and shows its Undo. An action that changed nothing leaves the bar as it is.
    @discardableResult
    func run(_ action: (PuzzleStore) throws -> OrganizeUndo?) -> OrganizeUndo? {
        let done = Organizing.run(in: modelContext, errorMessage: $errorMessage, action)
        if let done { undo = done }
        return done
    }

    func bringBack(_ chosen: LibrarySelection) { run { try $0.bringBack(chosen) } }

    func archiveSeries() {
        let done = Organizing.run(in: modelContext, errorMessage: $errorMessage) { try $0.archive(LibrarySelection(series: [seriesID])) }
        if let done { onLeave(done) }
    }

    /// Its puzzles go to "Not in a Folder", which is shown open and in view,
    /// so nobody thinks they are gone.
    private func deleteFolder(_ id: UUID) {
        guard let done = run({ try $0.deleteFolder(id) }), done.puzzleCount > 0 else { return }
        settings.showsFinished = true
        scrollTarget = SeriesPuzzleSections.looseID
    }

    /// Shows a new folder, which is the last one.
    func named(_ done: OrganizeUndo) {
        undo = done
        if let made = done.change.folders.first, made.after == nil { scrollTarget = made.id }
    }

    /// What the person chose in a puzzle's sheet, once that has closed.
    func remove(_ id: UUID, _ removal: PuzzleOrganizeSheet.Removal) {
        switch removal {
        case .archive: perform(.archive(puzzle: id))
        case .delete: perform(.delete(puzzle: id))
        }
    }

    // MARK: After a question or Select

    /// The selected puzzles were moved or archived.
    func finishSelecting(_ done: OrganizeUndo) {
        endSelecting()
        undo = done
        // The Undo knows where they are now as what it would change.
        if let folder = done.change.puzzles.first?.before?.folderID { scrollTarget = folder }
    }

    func endSelecting() {
        settings.isSelecting = false
        settings.ticked = IDSet()
    }

    func archivedInstead(_ done: OrganizeUndo) {
        if done.change.series.isEmpty { finishSelecting(done) } else { onLeave(done) }
    }

    func deleted() {
        endSelecting()
        undo = nil
        // Asked of the store: the page may not have heard yet.
        if (try? PuzzleStore(context: modelContext).series(withID: seriesID)) == .some(nil) { onLeave(nil) }
    }
}
