// The list of every puzzle series, reached from the library.

import SwiftData
import SwiftUI

/// Every series with the number of puzzles in it. Opening one is passed in
/// so this screen does not decide how the next one is shown.
struct SeriesListScreen: View {
    let onOpen: (UUID) -> Void

    @Environment(\.modelContext) private var modelContext
    @Query private var series: [SeriesRecord]
    @Query private var puzzles: [PuzzleRecord]
    /// The series waiting for the person to confirm its deletion.
    @State private var pendingDeletion: SeriesEntry?
    @State private var errorMessage: String?

    var body: some View {
        content
            .navigationTitle("Series")
            .alert("Delete “\(pendingDeletion?.name ?? "")”?",
                   isPresented: isAskingToDelete,
                   presenting: pendingDeletion) { entry in
                Button("Delete", role: .destructive) { delete(entry) }
                Button("Cancel", role: .cancel) {}
            } message: { _ in
                Text(SeriesWording.deleteMessage)
            }
            .background { SeriesErrorAlert(message: $errorMessage) }
    }

    @ViewBuilder private var content: some View {
        if series.isEmpty {
            ContentUnavailableView("No Series", systemImage: "square.stack",
                                   description: Text(SeriesWording.howToStart))
        } else {
            List {
                Section {
                    ForEach(entries) { entry in
                        Button { onOpen(entry.id) } label: { SeriesRow(entry: entry) }
                            .tint(.primary)
                            .contextMenu {
                                Button("Delete", systemImage: "trash", role: .destructive) { pendingDeletion = entry }
                            }
                            // Not a destructive role: that removes the row before the person answers.
                            .swipeActions(edge: .trailing, allowsFullSwipe: false) {
                                Button("Delete", systemImage: "trash") { pendingDeletion = entry }
                                    .tint(.red)
                            }
                    }
                } footer: {
                    Text(SeriesWording.whatASeriesIs)
                }
            }
        }
    }

    private var entries: [SeriesEntry] {
        SeriesEntries.make(series: series.map { ($0.id, $0.title) }, puzzleSeriesIDs: puzzles.map(\.seriesID))
    }

    private var isAskingToDelete: Binding<Bool> {
        Binding { pendingDeletion != nil } set: { if !$0 { pendingDeletion = nil } }
    }

    private func delete(_ entry: SeriesEntry) {
        guard let record = series.first(where: { $0.id == entry.id }) else { return }
        guard let problem = SeriesEditor(context: modelContext).delete(record) else { return }
        let message = "“\(entry.name)” couldn't be deleted. \(problem)"
        Task {
            // SwiftUI drops an alert asked for while another is still closing.
            try? await Task.sleep(for: .milliseconds(500))
            errorMessage = message
        }
    }
}

/// One series in the list. The name always wraps and is never cut off.
struct SeriesRow: View {
    let entry: SeriesEntry

    var body: some View {
        HStack(spacing: 8) {
            VStack(alignment: .leading, spacing: 4) {
                Text(entry.name)
                    .font(.headline)
                    .foregroundStyle(.primary)
                Text(entry.puzzleCountText)
                    .font(.subheadline)
                    .foregroundStyle(Color.primary.opacity(0.75))
            }
            .multilineTextAlignment(.leading)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
            Image(systemName: "chevron.forward")
                .font(.footnote.weight(.semibold))
                .foregroundStyle(.tertiary)
                .accessibilityHidden(true)
        }
        .contentShape(.rect)
    }
}

/// Words the series screens share.
enum SeriesWording {
    static let deleteMessage = "Its puzzles keep their names and marks. They just won't be in a series any more. "
        + "You can't undo this."
    static let unreadable = "Its saved lists are damaged, so its names can't be shown or changed. "
        + "Its puzzles are not affected. You can delete the series and start it again."
    static let whatASeriesIs = "A series is a set of puzzles that share the same people, places and things. "
        + "When you set up a puzzle in a series you choose names from its lists instead of typing them."
    static let howToStart = "To start a series, open a puzzle, tap More, then Add to a Series."
}

/// A separate view for an error alert, so it does not compete with a
/// screen's confirmation alert.
struct SeriesErrorAlert: View {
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
