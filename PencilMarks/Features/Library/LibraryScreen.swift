// The library: every saved puzzle, in progress and finished.

import SwiftData
import SwiftUI

/// The list of saved puzzles. Opening, adding, importing and showing the
/// series are passed in so this screen does not name the screens they lead to.
struct LibraryScreen: View {
    let onOpen: (PuzzleRecord) -> Void
    let onNewPuzzle: () -> Void
    let onImportPuzzle: () -> Void
    let onShowSeries: () -> Void
    let onMakePuzzle: () -> Void

    @Environment(\.modelContext) private var modelContext
    @Query(sort: \PuzzleRecord.updatedAt, order: .reverse) private var puzzles: [PuzzleRecord]
    @Query private var series: [SeriesRecord]
    /// The puzzle waiting for the person to confirm its deletion.
    @State private var pendingDeletion: LibraryEntry?
    @State private var errorMessage: String?

    var body: some View {
        content
            .navigationTitle("Pencil Marks")
            .toolbar {
                // Shown only once there is a series to look at.
                if !series.isEmpty {
                    ToolbarItem(placement: .topBarLeading) {
                        Button("Series", action: onShowSeries)
                            .accessibilityHint("Shows your puzzle series")
                    }
                }
                if !puzzles.isEmpty {
                    ToolbarItem(placement: .primaryAction) { addMenu }
                }
            }
            .alert("Delete “\(pendingDeletion?.title ?? "")”?",
                   isPresented: isAskingToDelete,
                   presenting: pendingDeletion) { entry in
                Button("Delete", role: .destructive) { delete(entry) }
                Button("Cancel", role: .cancel) {}
            } message: { _ in
                Text("This deletes the puzzle and all your work on it. You can't undo this.")
            }
            .background { errorAlertHost }
    }

    @ViewBuilder private var content: some View {
        if puzzles.isEmpty {
            LibraryEmptyState(actions: actions)
        } else {
            let names = LibrarySeriesNames(series.map { ($0.id, $0.title) })
            let sections = LibrarySections(puzzles.map { entry(for: $0, seriesNames: names) })
            List {
                section("In Progress", sections.inProgress)
                section("Finished", sections.finished)
            }
        }
    }

    @ViewBuilder private func section(_ title: String, _ entries: [LibraryEntry]) -> some View {
        if !entries.isEmpty {
            Section(title) {
                ForEach(entries) { entry in
                    Button { open(entry.id) } label: { LibraryRow(entry: entry) }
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
            }
        }
    }

    private var addMenu: some View {
        Menu("Add Puzzle", systemImage: "plus") {
            Button("Type In a Puzzle", systemImage: "keyboard", action: actions.typeIn)
            Button("Scan or Import a Page", systemImage: "doc.viewfinder", action: actions.importPage)
            Button("Try the Sample Puzzle", systemImage: "sparkles", action: actions.trySample)
            Button("Make a Puzzle", systemImage: "wand.and.stars", action: actions.makePuzzle)
        }
    }

    /// A separate view for the error alert, so it does not compete with the delete alert.
    private var errorAlertHost: some View {
        Color.clear.alert("Something went wrong", isPresented: isShowingError) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(errorMessage ?? "")
        }
    }

    private var actions: LibraryAddActions {
        LibraryAddActions(typeIn: onNewPuzzle, importPage: onImportPuzzle, trySample: addSample,
                          makePuzzle: onMakePuzzle)
    }

    private var isAskingToDelete: Binding<Bool> {
        Binding { pendingDeletion != nil } set: { if !$0 { pendingDeletion = nil } }
    }

    private var isShowingError: Binding<Bool> {
        Binding { errorMessage != nil } set: { if !$0 { errorMessage = nil } }
    }

    private func entry(for record: PuzzleRecord, seriesNames: LibrarySeriesNames) -> LibraryEntry {
        LibraryEntry(id: record.id, title: record.title, summary: record.summary,
                     updatedAt: record.updatedAt, isFinished: record.isFinished,
                     seriesName: seriesNames.name(for: record.seriesID))
    }

    private func open(_ id: UUID) {
        guard let record = puzzles.first(where: { $0.id == id }) else { return }
        onOpen(record)
    }

    private func addSample() {
        do {
            onOpen(try PuzzleStore(context: modelContext).addSamplePuzzle())
        } catch {
            errorMessage = "The sample puzzle couldn't be added. \(error.localizedDescription)"
        }
    }

    private func delete(_ entry: LibraryEntry) {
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
