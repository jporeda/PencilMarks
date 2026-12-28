// The Series section of the home screen: every series, a + to make one,
// and the sheet and alerts those lead to.

import SwiftData
import SwiftUI

/// Every series with how many of its puzzles are in progress and finished, under a heading with a +.
struct SeriesHomeSection: View {
    let entries: [SeriesEntry]
    let onOpen: (UUID) -> Void
    let onNew: () -> Void
    let onDelete: (SeriesEntry) -> Void
    /// Archives a series; nil on a page that doesn't offer it.
    var onArchive: ((SeriesEntry) -> Void)?

    var body: some View {
        Section {
            if entries.isEmpty {
                Text("No Series Yet").foregroundStyle(.secondary)
            }
            ForEach(entries) { entry in
                Button { onOpen(entry.id) } label: { SeriesRow(title: entry.name, detail: entry.countText) }
                    .tint(.primary)
                    .contextMenu {
                        if let onArchive { Button("Archive", systemImage: "archivebox") { onArchive(entry) } }
                        Button("Delete", systemImage: "trash", role: .destructive) { onDelete(entry) }
                    }
                    // Not a destructive role: that removes the row before the person answers.
                    .swipeActions(edge: .trailing, allowsFullSwipe: false) {
                        Button("Delete", systemImage: "trash") { onDelete(entry) }
                            .tint(.red)
                        if let onArchive {
                            Button("Archive", systemImage: "archivebox") { onArchive(entry) }.tint(PageColor.solid)
                        }
                    }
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

/// The sheet that names a new series and the question before one is
/// deleted, for the screen that shows `SeriesHomeSection`.
struct SeriesHomeDialogs: ViewModifier {
    @Binding var isNaming: Bool
    /// The series waiting for the person to confirm its deletion.
    @Binding var pendingDeletion: SeriesEntry?
    let onOpen: (UUID) -> Void
    /// Gets what takes it back when the person archives the series instead.
    var onArchived: (OrganizeUndo) -> Void = { _ in }

    @Environment(\.modelContext) private var modelContext
    /// The series just made, opened once the sheet that named it has closed.
    @State private var createdID: UUID?

    func body(content: Content) -> some View {
        content
            .sheet(isPresented: $isNaming, onDismiss: openCreated) { newSeriesSheet }
            .deleteQuestion(about: asked, onArchived: onArchived, onDeleted: {})
    }

    private var asked: Binding<LibrarySelection?> {
        Binding { pendingDeletion.map { LibrarySelection(series: [$0.id]) } } set: { if $0 == nil { pendingDeletion = nil } }
    }

    private var newSeriesSheet: some View {
        SeriesNameSheet(edit: .newSeries, startingText: "") { name in
            SeriesEditor(context: modelContext).create(named: name) { createdID = $0 }
        } onClose: {
            isNaming = false
        }
        .presentationDetents([.medium, .large])
        .presentationSizing(.page)
    }

    private func openCreated() {
        guard let id = createdID else { return }
        createdID = nil
        onOpen(id)
    }
}

/// A series in a list, with a line about it. The name always wraps and is never cut off.
struct SeriesRow: View {
    let title: String
    let detail: String

    var body: some View {
        HStack(spacing: 8) {
            VStack(alignment: .leading, spacing: 4) {
                Text(title)
                    .font(.headline)
                    .foregroundStyle(.primary)
                Text(detail)
                    .font(.subheadline)
                    .foregroundStyle(Color.primary.opacity(0.75))
            }
            .multilineTextAlignment(.leading)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
            RowChevron()
        }
        .contentShape(.rect)
    }
}

/// Words the series screens share.
enum SeriesWording {
    static let deleteCategoryMessage = "The category and the names in it leave the series. "
        + "Puzzles you have already saved keep their names."
    static let unreadable = "Its saved categories are damaged, so its names can't be shown or changed. "
        + "Deleting the series deletes its puzzles too."
    static let whatASeriesIs = "A series is a set of puzzles that share the same people, places and things. "
        + "You set up its categories once, then make and play its puzzles there."
    static let whatACategoryIs = "A category is a group of names to choose from, such as People, Places or Things. "
        + "Add as many as you like."
}
