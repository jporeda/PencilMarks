// The home screen: Random at the top, then the series, then the
// saved puzzles that are in no series.

import SwiftData
import SwiftUI

/// The home screen's list. Opening, adding and importing are passed in so
/// this screen does not name the screens they lead to.
struct LibraryScreen: View {
    /// When this copy of the app was built; nil shows nothing.
    var buildTime: Date?
    let onOpen: (PuzzleRecord) -> Void
    let onNewPuzzle: () -> Void
    let onImportPuzzle: () -> Void
    let onOpenSeries: (UUID) -> Void
    let onRandomPuzzle: () -> Void
    let onExport: () -> Void
    let onImportFiles: () -> Void
    let onPrivacyPolicy: () -> Void

    @Environment(\.modelContext) private var modelContext
    @Query(sort: \PuzzleRecord.updatedAt, order: .reverse) private var puzzles: [PuzzleRecord]
    @Query private var series: [SeriesRecord]
    /// The puzzle waiting for the person to confirm its deletion.
    @State private var pendingDeletion: PuzzleEntry?
    @State private var isNamingSeries = false
    @State private var pendingSeriesDeletion: SeriesEntry?
    @State private var errorMessage: String?

    var body: some View {
        content
            .navigationTitle("Pencil Marks")
            .toolbar {
                ToolbarItemGroup(placement: .primaryAction) {
                    transferMenu
                    addMenu
                }
            }
            .modifier(SeriesHomeDialogs(isNaming: $isNamingSeries, pendingDeletion: $pendingSeriesDeletion,
                                        onOpen: onOpenSeries))
            .modifier(PuzzleDeletionDialogs(pending: $pendingDeletion, puzzles: puzzles))
            .background { ErrorAlert(message: $errorMessage) }
    }

    private var content: some View {
        List {
            if let buildTime {
                Text("Built \(buildTime.formatted(date: .abbreviated, time: .shortened))")
                    .font(.footnote)
                    .foregroundStyle(Color.primary.opacity(0.7))
                    .fixedSize(horizontal: false, vertical: true)
                    .listRowBackground(Color.clear)
                    .listRowInsets(EdgeInsets())
                    .listSectionSpacing(8)
            }
            Section { RandomPuzzleRow(action: onRandomPuzzle) }
            SeriesHomeSection(entries: seriesEntries, onOpen: onOpenSeries,
                              onNew: { isNamingSeries = true },
                              onDelete: { pendingSeriesDeletion = $0 })
            PuzzleListSections(loosePuzzles, onOpen: open, onDelete: { pendingDeletion = $0 })
            Section { PrivacyPolicyLink(action: onPrivacyPolicy) }
        }
        // Lets the build time be as low as its words. Other rows are taller by themselves.
        .environment(\.defaultMinListRowHeight, 0)
    }

    /// The puzzles in no saved series. A series' own are on its page.
    private var loosePuzzles: [PuzzleRecord] {
        let saved = Set(series.map(\.id))
        return puzzles.filter { puzzle in puzzle.seriesID.map { !saved.contains($0) } ?? true }
    }

    private var seriesEntries: [SeriesEntry] {
        SeriesEntries.make(series: series.map { ($0.id, $0.title) }, puzzles: puzzles.map { ($0.seriesID, $0.isFinished) })
    }

    private var transferMenu: some View {
        Menu("Import and Export", systemImage: "arrow.up.arrow.down") {
            Button("Export CSV", systemImage: "square.and.arrow.up", action: onExport)
            Button("Import CSV", systemImage: "square.and.arrow.down", action: onImportFiles)
        }
    }

    /// For puzzles the person brings. Not a +, which adds a series on this screen.
    private var addMenu: some View {
        Menu("Add Puzzle", systemImage: "square.and.pencil") {
            Button("Type In a Puzzle", systemImage: "keyboard", action: onNewPuzzle)
            Button("Scan or Import a Page", systemImage: "doc.viewfinder", action: onImportPuzzle)
            Button("Try the Sample Puzzle", systemImage: "sparkles", action: addSample)
        }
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
}
