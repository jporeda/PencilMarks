// The Archive: every series, folder and puzzle put out of the way, to open,
// bring back or delete forever.

import SwiftData
import SwiftUI

/// Lists what is archived. Bring Back works at once and leaves the row in
/// place with Undo; only deleting asks.
struct ArchiveScreen: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.openPlace) private var openPlace
    @Environment(\.dynamicTypeSize) private var typeSize
    @Query private var series: [SeriesRecord]
    @Query private var folders: [FolderRecord]
    @Query private var puzzles: [PuzzleRecord]
    @State private var list: ArchiveList?
    /// What takes each row back that was brought back by itself.
    @State private var undos: [UUID: OrganizeUndo] = [:]
    /// The bar after several were brought back together.
    @State private var undo: OrganizeUndo?
    @State private var requests = OrganizeRequests()
    @State private var isSelecting = false
    @State private var chosen: Set<UUID> = []

    var body: some View {
        let library = LibraryContents(series: series, folders: folders, puzzles: puzzles)
        let shown = list ?? ArchiveList(library)
        content(shown)
            .navigationTitle(isSelecting && !typeSize.isAccessibilitySize ? selectedText(in: shown) : "Archive")
            .navigationBarTitleDisplayMode(.inline)
            .navigationBarBackButtonHidden(isSelecting)
            .toolbar { toolbar(shown) }
            .organizing($requests, undo: $undo, onDeleted: stopSelecting)
            .safeAreaInset(edge: .bottom, spacing: 0) {
                if isSelecting { bottomBar(picked(in: shown), in: shown) }
            }
            .onChange(of: library, initial: true) {
                var next = list ?? ArchiveList(library)
                next.follow(library)
                list = next
                // Archived again some other way: its Undo is of no use.
                undos = undos.filter { !next.archivedIDs.contains($0.key) }
            }
    }

    private func content(_ shown: ArchiveList) -> some View {
        List {
            if isSelecting, typeSize.isAccessibilitySize {
                Text(selectedText(in: shown)).font(.headline).foregroundStyle(PageColor.quietText)
                    .listRowBackground(Color.clear).accessibilityAddTraits(.isHeader)
            }
            section("Series", shown.series)
            section("Folders", shown.folders)
            section("Puzzles", shown.puzzles)
        }
        // Over the list, not in place of it, so the page stays the same.
        .overlay { if shown.isEmpty { ArchiveEmptyView() } }
    }

    @ViewBuilder private func section(_ title: String, _ rows: [ArchiveRowItem]) -> some View {
        if !rows.isEmpty {
            Section {
                ForEach(rows) { item in
                    ArchiveRow(item: item, canUndo: undos[item.id] != nil,
                               isSelected: isSelecting ? chosen.contains(item.id) : nil,
                               onOpen: { isSelecting ? toggle(item) : open(item.entry) },
                               onBringBack: { bringBack(item) }, onUndo: { takeBack(item) },
                               onDelete: { requests.deleting = item.selection })
                }
            } header: {
                Text(title).accessibilityAddTraits(.isHeader)
            }
        }
    }

    // MARK: Actions

    private func open(_ entry: ArchiveEntry) {
        switch entry.kind {
        case .series: openPlace(.series(entry.id, folder: nil))
        case .folder: if let owner = entry.seriesID { openPlace(.series(owner, folder: entry.id)) }
        case .puzzle: openPlace(.puzzle(entry.id, clue: nil, notes: false))
        }
    }

    private func bringBack(_ item: ArchiveRowItem) {
        attempt {
            guard let done = try PuzzleStore(context: modelContext).bringBack(item.selection) else { return }
            undos[item.id] = done
            undo = nil
            PageAnnouncement.say(done.message)
        }
    }

    private func takeBack(_ item: ArchiveRowItem) {
        // A second fast tap finds nothing left to take back.
        guard let done = undos.removeValue(forKey: item.id) else { return }
        attempt {
            try PuzzleStore(context: modelContext).undo(done)
            PageAnnouncement.say("\(item.entry.title) is in the Archive.")
        }
    }

    private func bringBackChosen(_ ids: Set<UUID>, in shown: ArchiveList) {
        attempt {
            if let done = try PuzzleStore(context: modelContext).bringBack(shown.selection(of: ids)) { undo = done }
            stopSelecting()
        }
    }

    private func attempt(_ work: () throws -> Void) {
        do { try work() } catch { requests.problem = error.localizedDescription }
    }

    // MARK: Selecting

    /// The ticks on what is still in the Archive.
    private func picked(in shown: ArchiveList) -> Set<UUID> { chosen.intersection(shown.archivedIDs) }

    private func selectedText(in shown: ArchiveList) -> String { "\(picked(in: shown).count) selected" }

    private func toggle(_ item: ArchiveRowItem) {
        guard !item.isBack else { return }
        chosen.formSymmetricDifference([item.id])
    }

    private func stopSelecting() {
        isSelecting = false
        chosen = []
    }

    @ToolbarContentBuilder private func toolbar(_ shown: ArchiveList) -> some ToolbarContent {
        if isSelecting {
            let hasAll = picked(in: shown) == shown.archivedIDs
            ToolbarItem(placement: .topBarLeading) {
                Button(hasAll ? "Select None" : "Select All") { chosen = hasAll ? [] : shown.archivedIDs }
            }
            ToolbarItem(placement: .confirmationAction) { Button("Done", action: stopSelecting) }
        } else {
            ToolbarItem(placement: .primaryAction) {
                Button("Select") {
                    undo = nil
                    isSelecting = true
                }
                .disabled(shown.archivedIDs.isEmpty)
            }
        }
    }

    private func bottomBar(_ ids: Set<UUID>, in shown: ArchiveList) -> some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 12) { barButtons(ids, in: shown) }
            VStack(spacing: 8) { barButtons(ids, in: shown) }
        }
        .disabled(ids.isEmpty)
        .padding(.horizontal, 16)
        .padding(.vertical, 8)
        .frame(maxWidth: .infinity)
        .background(.bar)
    }

    @ViewBuilder private func barButtons(_ ids: Set<UUID>, in shown: ArchiveList) -> some View {
        Button("Bring Back") { bringBackChosen(ids, in: shown) }
            .buttonStyle(ArchiveBarButtonStyle(color: PageColor.link))
        Button("Delete Forever", role: .destructive) { requests.deleting = shown.selection(of: ids) }
            .buttonStyle(ArchiveBarButtonStyle(color: .red))
    }
}

/// What the Archive says when nothing is in it.
private struct ArchiveEmptyView: View {
    var body: some View {
        // Scrolls, since at the largest text sizes it is higher than the page.
        ScrollView {
            VStack(spacing: 8) {
                Image(systemName: "archivebox").font(.largeTitle).foregroundStyle(PageColor.quietText).accessibilityHidden(true)
                Text("Nothing in the Archive").font(.headline).accessibilityAddTraits(.isHeader)
                Text("Archive puts a series, a folder or a puzzle out of the way. It keeps everything, and you can bring it back here.")
                    .quietText()
            }
            .multilineTextAlignment(.center)
            .padding(32)
            .frame(maxWidth: .infinity)
            .padding(.top, 80)
        }
        .scrollBounceBehavior(.basedOnSize)
    }
}

/// A button of the bar at the bottom while selecting. Its words wrap.
private struct ArchiveBarButtonStyle: ButtonStyle {
    let color: Color
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .fontWeight(.semibold)
            .multilineTextAlignment(.center)
            .foregroundStyle(isEnabled ? color : Color.secondary)
            .frame(maxWidth: .infinity, minHeight: 44)
            .contentShape(.rect)
            .opacity(configuration.isPressed ? 0.6 : 1)
    }
}
