// The list of saved puzzles that the home screen and a series' page both
// show: its rows, its two sections, and deleting a puzzle.

import SwiftData
import SwiftUI

extension PuzzleEntry {
    init(_ record: PuzzleRecord) {
        self.init(id: record.id, title: record.title, summary: record.summary,
                  updatedAt: record.updatedAt, isFinished: record.isFinished)
    }
}

/// The In Progress and Finished sections, each shown only when it has puzzles.
/// On a series' page a long Finished section folds to one row.
struct PuzzleListSections: View {
    let sections: PuzzleSections
    /// Whether finished puzzles show when there are enough to fold; nil on a page that never folds them.
    let isFinishedOpen: Binding<Bool>?
    let onOpen: (UUID) -> Void
    let onDelete: (PuzzleEntry) -> Void

    init(_ puzzles: [PuzzleRecord], folding isFinishedOpen: Binding<Bool>? = nil,
         onOpen: @escaping (UUID) -> Void, onDelete: @escaping (PuzzleEntry) -> Void) {
        sections = PuzzleSections(puzzles.map(PuzzleEntry.init))
        self.isFinishedOpen = isFinishedOpen
        self.onOpen = onOpen
        self.onDelete = onDelete
    }

    var body: some View {
        section("In Progress", sections.inProgress)
        if let isFinishedOpen, sections.foldsFinished {
            Section {
                FinishedPuzzlesRow(count: sections.finished.count, isOpen: isFinishedOpen)
                if isFinishedOpen.wrappedValue { rows(sections.finished) }
            }
        } else {
            section("Finished", sections.finished)
        }
    }

    @ViewBuilder private func section(_ title: String, _ entries: [PuzzleEntry]) -> some View {
        if !entries.isEmpty {
            Section(title) { rows(entries) }
        }
    }

    private func rows(_ entries: [PuzzleEntry]) -> some View {
        ForEach(entries) { entry in
            Button { onOpen(entry.id) } label: {
                HStack(spacing: 8) {
                    PuzzleRow(entry: entry)
                    if isFinishedOpen != nil { RowChevron() }
                }
            }
                .tint(.primary)
                .contextMenu {
                    Button("Delete", systemImage: "trash", role: .destructive) { onDelete(entry) }
                }
                // Not a destructive role: that removes the row before the person answers.
                .swipeActions(edge: .trailing, allowsFullSwipe: false) {
                    Button("Delete", systemImage: "trash") { onDelete(entry) }
                        .tint(.red)
                }
        }
    }
}

/// The row that shows and hides a series' finished puzzles.
private struct FinishedPuzzlesRow: View {
    let count: Int
    @Binding var isOpen: Bool

    var body: some View {
        Button { isOpen.toggle() } label: {
            HStack(spacing: 8) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Finished").foregroundStyle(Color.primary)
                    Text("\(count) puzzles").font(.subheadline).foregroundStyle(Color.primary.opacity(0.7))
                }
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
                Image(systemName: isOpen ? "chevron.up" : "chevron.down")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(.secondary)
            }
            .contentShape(.rect)
        }
        .tint(.primary)
        .accessibilityLabel("Finished, \(count) puzzles")
        .accessibilityValue(isOpen ? "Shown" : "Hidden")
        .accessibilityHint(isOpen ? "Hides them" : "Shows them")
    }
}

/// One puzzle in the list. The title always wraps and is never
/// cut off.
struct PuzzleRow: View {
    let entry: PuzzleEntry

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(entry.title)
                .font(.headline)
                .foregroundStyle(.primary)
            Text(entry.summary)
                .font(.subheadline)
                .foregroundStyle(Color.primary.opacity(0.75))
            Text("Last worked on \(entry.updatedAt.formatted(date: .abbreviated, time: .shortened))")
                .font(.footnote)
                .foregroundStyle(Color.primary.opacity(0.75))
        }
        .multilineTextAlignment(.leading)
        .fixedSize(horizontal: false, vertical: true)
        .frame(maxWidth: .infinity, alignment: .leading)
        .contentShape(.rect)
    }
}

/// The arrow at the end of a row that opens something.
struct RowChevron: View {
    var body: some View {
        Image(systemName: "chevron.forward")
            .font(.footnote.weight(.semibold))
            .foregroundStyle(.tertiary)
            .accessibilityHidden(true)
    }
}

/// Asks before deleting a puzzle, for a screen that shows `PuzzleListSections`.
struct PuzzleDeletionDialogs: ViewModifier {
    /// The puzzle waiting for the person to confirm its deletion.
    @Binding var pending: PuzzleEntry?
    let puzzles: [PuzzleRecord]

    @Environment(\.modelContext) private var modelContext
    @State private var errorMessage: String?

    func body(content: Content) -> some View {
        content
            .background { deleteAlertHost }
            .background { ErrorAlert(message: $errorMessage) }
    }

    /// A separate view for this alert, so it does not compete with the screen's own.
    private var deleteAlertHost: some View {
        Color.clear.alert("Delete “\(pending?.title ?? "")”?", isPresented: isAsking, presenting: pending) { entry in
            Button("Delete", role: .destructive) { delete(entry) }
            Button("Cancel", role: .cancel) {}
        } message: { _ in
            Text("This deletes the puzzle and all your work on it. You can't undo this.")
        }
    }

    private var isAsking: Binding<Bool> {
        Binding { pending != nil } set: { if !$0 { pending = nil } }
    }

    private func delete(_ entry: PuzzleEntry) {
        guard let record = puzzles.first(where: { $0.id == entry.id }) else { return }
        do {
            try PuzzleStore(context: modelContext).delete(record)
        } catch {
            let message = "“\(entry.title)” couldn't be deleted. \(error.localizedDescription)"
            Task {
                // SwiftUI drops an alert asked for while another is still closing.
                try? await Task.sleep(for: .milliseconds(500))
                errorMessage = message
            }
        }
    }
}

/// A separate view for an error alert, so it does not compete with a
/// screen's confirmation alert.
struct ErrorAlert: View {
    @Binding var message: String?

    var body: some View {
        Color.clear.alert("Something went wrong", isPresented: isShowing) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(message ?? "")
        }
    }

    private var isShowing: Binding<Bool> {
        Binding { message != nil } set: { if !$0 { message = nil } }
    }
}
