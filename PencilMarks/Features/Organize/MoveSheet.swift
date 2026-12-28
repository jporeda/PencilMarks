// The sheet that moves puzzles to a folder of their series.

import SwiftData
import SwiftUI

/// Lists where the puzzles can go. One tap moves them and closes the sheet.
struct MoveSheet: View {
    let library: LibraryContents
    let seriesID: UUID
    let puzzleIDs: Set<UUID>
    let onDone: (OrganizeUndo) -> Void

    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    @State private var naming: NameBoxRequest?
    @State private var errorMessage: String?

    var body: some View {
        OrganizeSheet(title: "Move \(OrganizeWording.count(puzzleIDs.count, "Puzzle"))",
                      note: puzzleIDs.count == 1 ? "Tap where it goes." : "Tap where they go.", closing: .cancel, undo: .constant(nil)) {
            List {
                Button { naming = .init(kind: .newFolder(series: seriesID, with: puzzleIDs)) } label: {
                    row("New Folder", symbol: "folder.badge.plus", color: PageColor.link)
                }
                Button { move(to: nil) } label: { row(OrganizeWording.notInAFolder, symbol: "square.grid.3x3.fill") }
                ForEach(library.openFolders(in: seriesID)) { folder in
                    let count = library.puzzles(inFolder: folder.id).count { !library.isArchived($0) }
                    Button { move(to: folder.id) } label: {
                        row(folder.title, detail: count == 0 ? "No puzzles yet" : OrganizeWording.count(count, "puzzle"), symbol: "folder")
                    }
                }
            }
        }
        .nameBox($naming, onDone: finish)
        .background { ErrorAlert(message: $errorMessage) }
    }

    private func row(_ title: String, detail: String? = nil, symbol: String, color: Color = .primary) -> some View {
        HStack(spacing: 12) {
            Image(systemName: symbol).foregroundStyle(PageColor.link).frame(minWidth: 28).accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(title).foregroundStyle(color).fixedSize(horizontal: false, vertical: true)
                if let detail { Text(detail).quietText() }
            }
            .multilineTextAlignment(.leading)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .contentShape(.rect)
    }

    private func move(to folderID: UUID?) {
        let done = Organizing.run(in: modelContext, errorMessage: $errorMessage) { try $0.movePuzzles(puzzleIDs, toFolder: folderID) }
        // Nothing to do when they are all there already.
        if errorMessage == nil { finish(done) }
    }

    private func finish(_ undo: OrganizeUndo?) {
        dismiss()
        if let undo { onDone(undo) }
    }
}
