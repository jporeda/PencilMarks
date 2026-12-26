// The root of the app: the library, and the wiring from it to the setup,
// import, puzzle and series screens, so those screens never name each other.

import SwiftData
import SwiftUI

/// The library in a navigation stack, with the sheets and destinations it opens.
struct RootView: View {
    @Environment(\.modelContext) private var modelContext
    @State private var path: [RootRoute]
    @State private var sheet: RootSheet?
    @State private var errorMessage: String?

    /// Opens on the library, or with screens already pushed onto it.
    init(path: [RootRoute] = []) {
        _path = State(initialValue: path)
    }

    var body: some View {
        NavigationStack(path: $path) {
            LibraryScreen(onOpen: { path.append(.puzzle($0.id)) },
                          onNewPuzzle: { sheet = .setup(.blank()) },
                          onImportPuzzle: { sheet = .importer },
                          onShowSeries: { path.append(.seriesList) },
                          onMakePuzzle: { sheet = .make })
                .navigationDestination(for: RootRoute.self) { route in
                    switch route {
                    case .puzzle(let id): PuzzleHost(puzzleID: id)
                    case .seriesList: SeriesListScreen(onOpen: { path.append(.series($0)) })
                    case .series(let id): SeriesDetailScreen(seriesID: id) { leaveDeletedSeries(id) }
                    }
                }
        }
        .sheet(item: $sheet) { sheet in
            switch sheet {
            case .setup(let draft):
                PuzzleSetupScreen(draft: draft,
                                  onSave: { saved, series in
                                      let record = try PuzzleStore(context: modelContext)
                                          .createGridPuzzle(from: saved, in: series)
                                      self.sheet = nil
                                      path.append(.puzzle(record.id))
                                  },
                                  onCancel: { self.sheet = nil })
                    .presentationSizing(.page)
            case .importer:
                ImportPuzzleScreen(onFinish: { draft in self.sheet = .setup(draft) },
                                   onCancel: { self.sheet = nil })
                    .presentationSizing(.page)
            case .make:
                MakePuzzleScreen(onMade: { record in
                                     self.sheet = nil
                                     path.append(.puzzle(record.id))
                                 },
                                 onCancel: { self.sheet = nil })
                    .presentationSizing(.page)
            }
        }
    }
}

private extension RootView {
    /// Goes back from a series that was just deleted on its own page.
    func leaveDeletedSeries(_ id: UUID) {
        let remaining = (try? PuzzleStore(context: modelContext).allSeries()) ?? []
        path = RootRoute.path(path, afterDeletingSeries: id, seriesRemain: !remaining.isEmpty)
    }
}

/// The screens `RootView` can push onto the library.
enum RootRoute: Hashable {
    case puzzle(UUID)
    case seriesList
    case series(UUID)

    /// Where to be once a series has been deleted from its own page: back
    /// on the list of series, or on the library when no series is left,
    /// since the list would have nothing to show.
    static func path(_ path: [RootRoute], afterDeletingSeries id: UUID, seriesRemain: Bool) -> [RootRoute] {
        path.filter { route in
            switch route {
            case .puzzle: true
            case .seriesList: seriesRemain
            case .series(let shown): shown != id && seriesRemain
            }
        }
    }
}

/// The sheets `RootView` can show.
private enum RootSheet: Identifiable {
    case setup(PuzzleDraft)
    case importer
    case make

    var id: String {
        switch self {
        case .setup: "setup"
        case .importer: "importer"
        case .make: "make"
        }
    }
}

/// Opens one saved puzzle by id and shows its screen, or says why it can't.
private struct PuzzleHost: View {
    let puzzleID: UUID
    @Environment(\.modelContext) private var modelContext
    @State private var session: GridPuzzleSession?
    @State private var puzzle: PuzzleRecord?
    @State private var failure: String?

    var body: some View {
        Group {
            if let session, let puzzle {
                GridPuzzleScreen(session: session, puzzle: puzzle)
            } else if let failure {
                ContentUnavailableView("This puzzle can't be opened",
                                       systemImage: "exclamationmark.triangle",
                                       description: Text(failure))
            } else {
                ProgressView()
            }
        }
        .task(id: puzzleID) { open() }
    }

    private func open() {
        guard session == nil else { return }
        do {
            let wanted = puzzleID
            let records = try modelContext.fetch(
                FetchDescriptor<PuzzleRecord>(predicate: #Predicate { $0.id == wanted }))
            guard let record = records.first else {
                failure = "The puzzle is no longer in your library."
                return
            }
            puzzle = record
            session = try GridPuzzleSession(record: record, context: modelContext)
        } catch {
            failure = error.localizedDescription
        }
    }
}
