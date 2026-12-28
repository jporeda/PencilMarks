// The parts of the home screen's list: its series, its loose puzzles and
// the row that opens the Archive.

import SwiftUI

/// Every series with how many of its puzzles are in progress and finished, under a heading with a +.
struct LibrarySeriesSection: View {
    let entries: [SeriesEntry]
    let onOpen: (UUID) -> Void
    let onNew: () -> Void
    let onArchive: (UUID) -> Void
    let onDelete: (UUID) -> Void

    var body: some View {
        Section {
            if entries.isEmpty {
                Text("No Series Yet").foregroundStyle(.secondary)
            }
            ForEach(entries) { entry in
                Button { onOpen(entry.id) } label: { SeriesRow(title: entry.name, detail: entry.countText) }
                    .tint(.primary)
                    .contextMenu {
                        Button("Archive", systemImage: "archivebox") { onArchive(entry.id) }
                        Button("Delete", systemImage: "trash", role: .destructive) { onDelete(entry.id) }
                    }
                    .archiveAndDeleteSwipe(onArchive: { onArchive(entry.id) }, onDelete: { onDelete(entry.id) })
            }
        } header: {
            HStack {
                Text("Series").accessibilityAddTraits(.isHeader)
                Spacer()
                Button(action: onNew) {
                    Image(systemName: "plus")
                        .font(.title3.weight(.semibold))
                        .frame(minWidth: 44, minHeight: 44)
                        .contentShape(.rect)
                }
                .accessibilityLabel("New Series")
            }
        } footer: {
            if entries.isEmpty { Text(SeriesWording.whatASeriesIs) }
        }
    }
}

/// The puzzles in no series, as In Progress and Finished. More than 3 finished ones fold to a row.
struct LibraryPuzzleSections: View {
    let items: [PuzzleListItem]
    @Binding var isFinishedOpen: Bool
    let onOpen: (UUID) -> Void
    let onOrganize: (UUID) -> Void
    let onArchive: (UUID) -> Void
    let onDelete: (UUID) -> Void

    var body: some View {
        let group = PuzzleGroup(items)
        if !group.inProgress.isEmpty {
            Section("In Progress") { rows(group.inProgress) }
        }
        if group.foldsFinished {
            Section {
                FinishedFoldRow(count: group.finished.count, isOpen: $isFinishedOpen)
                if isFinishedOpen { rows(group.finished) }
            }
        } else if !group.finished.isEmpty {
            Section("Finished") { rows(group.finished) }
        }
    }

    private func rows(_ items: [PuzzleListItem]) -> some View {
        ForEach(items) { item in
            OrganizedPuzzleRow(item: item, secondLine: item.puzzle.summary,
                               onOpen: { onOpen(item.id) }, onMore: { onOrganize(item.id) })
                .puzzleRowActions(organizeTitle: "Tags", onOrganize: { onOrganize(item.id) },
                                  onArchive: { onArchive(item.id) }, onDelete: { onDelete(item.id) })
        }
    }
}

/// The row that shows and hides the finished puzzles.
private struct FinishedFoldRow: View {
    let count: Int
    @Binding var isOpen: Bool

    var body: some View {
        Button { isOpen.toggle() } label: {
            HStack(spacing: 8) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Finished").foregroundStyle(Color.primary)
                    Text("\(count) puzzles").quietText()
                }
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
                Image(systemName: isOpen ? "chevron.up" : "chevron.down")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(PageColor.quietText)
            }
            .contentShape(.rect)
        }
        .tint(.primary)
        .accessibilityLabel("Finished, \(count) puzzles")
        .accessibilityValue(isOpen ? "Shown" : "Hidden")
        .accessibilityHint(isOpen ? "Hides them" : "Shows them")
    }
}

/// The last row of the home screen, there also when nothing is archived.
struct ArchiveLinkRow: View {
    /// "2 series, 1 folder, 2 puzzles" or "Nothing archived".
    let summary: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 12) {
                Image(systemName: "archivebox")
                    .font(.title3)
                    .foregroundStyle(PageColor.link)
                VStack(alignment: .leading, spacing: 4) {
                    Text("Archive").foregroundStyle(Color.primary)
                    Text(summary).quietText()
                }
                .multilineTextAlignment(.leading)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
                RowChevron()
            }
            .contentShape(.rect)
        }
        .tint(.primary)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Archive, \(summary)")
        .accessibilityAddTraits(.isButton)
    }
}
