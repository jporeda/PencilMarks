// The sheet "..." opens on a puzzle: its folder, its tags, Rename, Archive and Delete.

import SwiftData
import SwiftUI

/// Every tap is saved right away and can be taken back from the bar in the sheet.
struct PuzzleOrganizeSheet: View {
    enum Removal { case archive, delete }

    let puzzleID: UUID
    /// False in the open puzzle, where the sheet is only for folder and tags: its own "..." has Edit Names.
    var offersRemoval = true
    /// Told once the sheet has closed that the person wants the puzzle archived or deleted.
    let onRemove: (Removal) -> Void
    /// Gets the last thing done here once the sheet closes, for the page's Undo bar.
    var onDone: (OrganizeUndo) -> Void = { _ in }

    @Environment(\.modelContext) private var modelContext
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.dismiss) private var dismiss
    @Query private var series: [SeriesRecord]
    @Query private var folders: [FolderRecord]
    @Query private var puzzles: [PuzzleRecord]
    @Query private var tags: [TagRecord]
    @State private var undo: OrganizeUndo?
    @State private var removal: Removal?
    @State private var naming: NameBoxRequest?
    /// The folders shown when there are many; nil until the sheet has opened.
    @State private var keptFolders: [UUID]?
    @State private var isShowingFolders = false
    @State private var isEditingTags = false
    @State private var errorMessage: String?

    var body: some View {
        let library = LibraryContents(series: series, folders: folders, puzzles: puzzles, tags: tags)
        let puzzle = library.puzzles.first { $0.id == puzzleID }
        OrganizeSheet(title: puzzle?.title ?? "", note: "Tap to change. Saved right away.", undo: $undo,
                      isCovered: naming != nil || isShowingFolders || isEditingTags) {
            if let puzzle {
                ScrollView {
                    VStack(alignment: .leading, spacing: 20) {
                        if let owner = library.series(puzzle.seriesID) { folderSection(of: puzzle, in: owner.id, library) }
                        tagSection(library)
                        if offersRemoval { actionsCard(puzzle) }
                    }
                    .padding(.horizontal, 20)
                    .padding(.vertical, 8)
                }
            }
        }
        .nameBox($naming) { undo = $0 }
        .sheet(isPresented: $isShowingFolders) {
            if let owner = puzzle?.seriesID {
                MoveSheet(library: library, seriesID: owner, puzzleIDs: [puzzleID]) { undo = $0 }
            }
        }
        .sheet(isPresented: $isEditingTags) {
            TagsSheet(library: library, seriesID: puzzle?.seriesID, undo: $undo)
        }
        .background { ErrorAlert(message: $errorMessage) }
        .onAppear {
            guard keptFolders == nil, let puzzle, let owner = puzzle.seriesID else { return }
            keptFolders = FolderChoices.kept(in: library, seriesID: owner, current: library.folder(of: puzzle)?.id)
        }
        // Deleted from elsewhere: there is nothing left to show.
        .onChange(of: puzzle == nil) { _, isGone in if isGone { dismiss() } }
        .onDisappear {
            if let removal { onRemove(removal) } else if let undo { onDone(undo) }
        }
    }

    private func folderSection(of puzzle: LibraryPuzzle, in seriesID: UUID, _ library: LibraryContents) -> some View {
        let current = library.folder(of: puzzle)?.id
        let choices = FolderChoices(library, in: seriesID, current: current, kept: keptFolders ?? [])
        return VStack(alignment: .leading, spacing: 10) {
            heading("Folder")
            FlowLayout(isOnePerLine: typeSize.isAccessibilitySize) {
                Bubble(title: OrganizeWording.notInAFolder, mark: current == nil ? .all : .none) { move(to: nil) }
                ForEach(choices.folders) { folder in
                    Bubble(title: folder.title, mark: current == folder.id ? .all : .none) { move(to: folder.id) }
                }
                if let count = choices.hiddenCount {
                    Bubble(title: "All \(count) Folders", symbol: "folder", isButton: true) { isShowingFolders = true }
                }
                Bubble(title: "New Folder", symbol: "plus", isButton: true) {
                    naming = .init(kind: .newFolder(series: seriesID, with: [puzzleID]))
                }
            }
        }
    }

    private func tagSection(_ library: LibraryContents) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            let layout = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading)) : AnyLayout(HStackLayout())
            layout {
                heading("Tags")
                if !typeSize.isAccessibilitySize { Spacer(minLength: 8) }
                if !library.tags.isEmpty {
                    Button("Edit Tags") { isEditingTags = true }
                        .foregroundStyle(PageColor.link)
                        .frame(minHeight: 44)
                }
            }
            // As tall without the button, so making the first tag moves nothing.
            .frame(minHeight: 44)
            TagBubbles(library: library, puzzleIDs: [puzzleID], onNew: { naming = .init(kind: .newTag(on: [puzzleID])) },
                       onDone: { undo = $0 })
        }
    }

    private func actionsCard(_ puzzle: LibraryPuzzle) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            actionButton("Rename", symbol: "pencil") {
                naming = .init(kind: .renamePuzzle(puzzleID, from: puzzle.title))
            }
            .foregroundStyle(PageColor.link)
            Divider().padding(.leading, 20)
            actionButton("Archive", symbol: "archivebox", detail: "Out of the way. You can bring it back.") { close(for: .archive) }
                .foregroundStyle(PageColor.link)
            Divider().padding(.leading, 20)
            actionButton("Delete", symbol: "trash", titleColor: PageColor.problem) { close(for: .delete) }
                .foregroundStyle(PageColor.problem)
        }
        .background(PageColor.card, in: .rect(cornerRadius: Corner.card))
    }

    /// Archives or deletes once the sheet is gone: a question asked now would be dropped.
    private func close(for wanted: Removal) {
        removal = wanted
        dismiss()
    }

    private func actionButton(_ title: String, symbol: String, detail: String? = nil, titleColor: Color = .primary,
                              action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 12) {
                Image(systemName: symbol).font(.title3).frame(minWidth: 28)
                VStack(alignment: .leading, spacing: 2) {
                    Text(title).foregroundStyle(titleColor)
                    if let detail { Text(detail).quietText() }
                }
                .multilineTextAlignment(.leading)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding(.horizontal, 18)
            .padding(.vertical, 10)
            .frame(minHeight: 52)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(title)
        .accessibilityHint(detail ?? "")
    }

    private func heading(_ title: String) -> some View {
        Text(title).font(.headline).foregroundStyle(PageColor.quietText).accessibilityAddTraits(.isHeader)
    }

    private func move(to folderID: UUID?) {
        let done = Organizing.run(in: modelContext, errorMessage: $errorMessage) { try $0.movePuzzles([puzzleID], toFolder: folderID) }
        if let done { undo = done }
    }
}
