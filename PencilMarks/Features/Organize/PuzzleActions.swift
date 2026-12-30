// What a page needs to organize the things it lists: a puzzle's sheet, the
// question before deleting, the Undo bar, and the same choices behind a slide and a long press.

import SwiftData
import SwiftUI

/// What is open over a page, or waits to be asked.
struct OrganizeRequests: Equatable {
    /// The puzzle whose sheet is open.
    var puzzleID: UUID?
    /// What the person asked to delete.
    var deleting: LibrarySelection?
    /// What went wrong, for the alert.
    var problem: String?
}

extension View {
    /// Adds the sheet, the question, the Undo bar and the alert that `requests` and `undo` ask for.
    /// `isCovered` is for a sheet of the page's own, over which the bar goes too.
    func organizing(_ requests: Binding<OrganizeRequests>, undo: Binding<OrganizeUndo?>, isCovered: Bool = false,
                    onDeleted: @escaping () -> Void = {}) -> some View {
        modifier(OrganizingModifier(requests: requests, undo: undo, isCovered: isCovered, onDeleted: onDeleted))
    }

    /// The choices of "..." on a puzzle's row, behind a slide to the left and a long press.
    /// Without a series there is only "Tags".
    func puzzleRowActions(organizeTitle: String = "Folder and Tags", isArchived: Bool = false, onOrganize: @escaping () -> Void,
                          onArchive: @escaping () -> Void, onDelete: @escaping () -> Void) -> some View {
        contextMenu {
            Button(organizeTitle, systemImage: "tag", action: onOrganize)
            if !isArchived { Button("Archive", systemImage: "archivebox", action: onArchive) }
            Button("Delete", systemImage: "trash", role: .destructive, action: onDelete)
        }
        .archiveAndDeleteSwipe(onArchive: isArchived ? nil : onArchive, onDelete: onDelete)
    }

    /// Slide to the left: Archive, Delete. Without Archive for something that is there already.
    func archiveAndDeleteSwipe(onArchive: (() -> Void)?, onDelete: @escaping () -> Void) -> some View {
        swipeActions(edge: .trailing, allowsFullSwipe: false) {
            // Not a destructive role: that removes the row before the person answers.
            Button("Delete", systemImage: "trash", action: onDelete).tint(PageColor.deleteSwipe)
            if let onArchive { Button("Archive", systemImage: "archivebox", action: onArchive).tint(PageColor.solid) }
        }
    }
}

private struct OrganizingModifier: ViewModifier {
    @Binding var requests: OrganizeRequests
    @Binding var undo: OrganizeUndo?
    let isCovered: Bool
    let onDeleted: () -> Void

    @Environment(\.modelContext) private var modelContext

    func body(content: Content) -> some View {
        content
            .undoBar($undo, isCovered: isCovered || requests.puzzleID != nil || requests.deleting != nil)
            .deleteQuestion(about: $requests.deleting, onArchived: { undo = $0 }, onDeleted: {
                undo = nil
                onDeleted()
            })
            .background { ErrorAlert(message: $requests.problem) }
            .sheet(item: sheetPuzzle) { puzzle in
                // Told once the sheet has closed, so the question isn't dropped.
                PuzzleOrganizeSheet(puzzleID: puzzle.id, onRemove: { remove(puzzle.id, $0) }, onDone: { undo = $0 })
            }
    }

    private var sheetPuzzle: Binding<SheetPuzzle?> {
        Binding { requests.puzzleID.map(SheetPuzzle.init) } set: { requests.puzzleID = $0?.id }
    }

    private func remove(_ puzzle: UUID, _ kind: PuzzleOrganizeSheet.Removal) {
        switch kind {
        case .archive: requests.archive(.init(puzzles: [puzzle]), in: modelContext, undo: &undo)
        case .delete: requests.deleting = LibrarySelection(puzzles: [puzzle])
        }
    }
}

private struct SheetPuzzle: Identifiable { let id: UUID }

extension OrganizeRequests {
    /// Archives at once and shows the bar. A second fast tap changes nothing and leaves the bar as it is.
    @MainActor
    mutating func archive(_ chosen: LibrarySelection, in context: ModelContext, undo: inout OrganizeUndo?) {
        do {
            if let done = try PuzzleStore(context: context).archive(chosen) { undo = done }
        } catch {
            problem = error.localizedDescription
        }
    }
}
