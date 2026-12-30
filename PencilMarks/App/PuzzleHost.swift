// Finds a saved puzzle or series for a screen that needs one.

import SwiftData
import SwiftUI

/// Finds a saved series for a sheet that needs one, or says why it can't.
struct SeriesHost<Content: View>: View {
    @Query private var records: [SeriesRecord]
    private let onCancel: () -> Void
    private let content: (SeriesRecord, PuzzleSeries) -> Content

    init(seriesID: UUID, onCancel: @escaping () -> Void,
         @ViewBuilder content: @escaping (SeriesRecord, PuzzleSeries) -> Content) {
        _records = Query(filter: #Predicate<SeriesRecord> { $0.id == seriesID })
        self.onCancel = onCancel
        self.content = content
    }

    var body: some View {
        if let record = records.first, let series = try? record.series() {
            content(record, series)
        } else {
            ContentUnavailableView {
                Label("This series can't be used", systemImage: "exclamationmark.triangle")
            } actions: {
                Button("Close", action: onCancel)
            }
        }
    }
}

/// Opens one saved puzzle by id and shows its screen, or says why it can't.
struct PuzzleHost: View {
    let puzzleID: UUID
    /// Where to open it: at a clue, or with the notes showing. Otherwise where the person left off.
    var clueID: UUID?
    var opensNotes = false
    /// Starts another puzzle, in the series given or in none.
    let onNewPuzzle: (UUID?) -> Void
    @Environment(\.modelContext) private var modelContext
    @State private var session: GridPuzzleSession?
    @State private var puzzle: PuzzleRecord?
    @State private var failure: String?
    /// The puzzle as it is saved now, also after a change from another device.
    @Query private var saved: [PuzzleRecord]

    init(puzzleID: UUID, clueID: UUID? = nil, opensNotes: Bool = false, onNewPuzzle: @escaping (UUID?) -> Void) {
        self.puzzleID = puzzleID
        self.clueID = clueID
        self.opensNotes = opensNotes
        self.onNewPuzzle = onNewPuzzle
        _saved = Query(filter: #Predicate<PuzzleRecord> { $0.id == puzzleID })
    }

    var body: some View {
        Group {
            if let session, let puzzle, !saved.isEmpty {
                GridPuzzleScreen(session: session, puzzle: puzzle, opensNotes: opensNotes,
                                 onNewPuzzle: { onNewPuzzle(openSeriesID(of: puzzle)) })
            } else if let failure = failure ?? (session == nil ? nil : Self.gone) {
                ContentUnavailableView("This puzzle can't be opened",
                                       systemImage: "exclamationmark.triangle",
                                       description: Text(failure))
            } else {
                ProgressView()
            }
        }
        .task(id: puzzleID) { open() }
        .onChange(of: saved.first.map(StoredPuzzleParts.init)) { session?.takeChangesFromOtherDevices() }
        // A newer version of the app may mark the puzzle as its own without other news.
        .onChange(of: saved.first?.formatVersion) { session?.takeChangesFromOtherDevices() }
    }

    private static let gone = "The puzzle is no longer in your library."

    /// The puzzle's series, unless it is archived: a new puzzle there would be out of sight.
    private func openSeriesID(of puzzle: PuzzleRecord) -> UUID? {
        let series = try? PuzzleStore(context: modelContext).series(for: puzzle)
        return series?.archivedAt == nil ? series?.id : nil
    }

    private func open() {
        guard session == nil else { return }
        do {
            let wanted = puzzleID
            let records = try modelContext.fetch(
                FetchDescriptor<PuzzleRecord>(predicate: #Predicate { $0.id == wanted }))
            guard let record = records.first else {
                failure = Self.gone
                return
            }
            puzzle = record
            #if DEBUG
            let opened = try GridPuzzleSession(record: record, context: modelContext,
                                               saver: { try UITestingStore.save($0, notes: record.notes) })
            UITestingStore.changeFromOtherDeviceIfAsked(to: puzzleID, in: modelContext.container)
            #else
            let opened = try GridPuzzleSession(record: record, context: modelContext)
            #endif
            // A clue deleted since the search changes nothing.
            if let clueID { opened.read(clueID) }
            session = opened
        } catch {
            failure = error.localizedDescription
        }
    }
}
