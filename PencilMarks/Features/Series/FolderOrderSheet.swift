// The sheet that puts a series' folders in another order.

import SwiftData
import SwiftUI

/// Every folder with an arrow up and down, and three lines to drag it by.
struct FolderOrderSheet: View {
    let library: LibraryContents
    let seriesID: UUID
    /// Gets the last change once the sheet closes, for the page's Undo bar.
    let onDone: (OrganizeUndo) -> Void

    @Environment(\.modelContext) private var modelContext
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var undo: OrganizeUndo?
    @State private var errorMessage: String?

    var body: some View {
        let folders = library.openFolders(in: seriesID)
        OrganizeSheet(title: "Folder Order", undo: $undo) {
            List {
                Section {
                    ForEach(folders) { folder in
                        row(folder, isFirst: folder.id == folders.first?.id, isLast: folder.id == folders.last?.id)
                    }
                    .onMove { from, to in
                        var ids = folders.map(\.id)
                        ids.move(fromOffsets: from, toOffset: to)
                        run { try $0.orderFolders(ids, in: seriesID) }
                    }
                } footer: {
                    Text("Tap the arrows, or drag the three lines.")
                }
            }
            // Shows the three lines.
            .environment(\.editMode, .constant(.active))
        }
        .background { ErrorAlert(message: $errorMessage) }
        .onDisappear { if let undo { onDone(undo) } }
    }

    private func row(_ folder: LibraryFolder, isFirst: Bool, isLast: Bool) -> some View {
        let count = library.puzzles(inFolder: folder.id).count { !library.isArchived($0) }
        let layout = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: 8)) : AnyLayout(HStackLayout(spacing: 0))
        return layout {
            VStack(alignment: .leading, spacing: 2) {
                Text(folder.title).font(.headline)
                Text(count == 0 ? "No puzzles yet" : OrganizeWording.count(count, "puzzle")).quietText()
            }
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityElement(children: .combine)
            HStack(spacing: 0) {
                arrow("chevron.up", "Move \(folder.title) up", folder.id, by: -1).disabled(isFirst)
                arrow("chevron.down", "Move \(folder.title) down", folder.id, by: 1).disabled(isLast)
            }
        }
        .buttonStyle(.borderless)
        .organizeRowInsets()
    }

    private func arrow(_ symbol: String, _ label: String, _ id: UUID, by places: Int) -> some View {
        Button { run { try $0.moveFolder(id, by: places) } } label: {
            Image(systemName: symbol).fontWeight(.semibold).frame(minWidth: 44, minHeight: 44).contentShape(.rect)
        }
        .accessibilityLabel(label)
    }

    private func run(_ action: (PuzzleStore) throws -> OrganizeUndo?) {
        if let done = Organizing.run(in: modelContext, errorMessage: $errorMessage, action) { undo = done }
    }
}
