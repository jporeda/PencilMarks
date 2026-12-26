// The root of the app: the library, and the wiring from it to the setup,
// import and puzzle screens, so those screens never name each other.

import SwiftData
import SwiftUI

/// The library in a navigation stack, with the sheets and destinations it opens.
struct RootView: View {
    @Environment(\.modelContext) private var modelContext
    @State private var path: [UUID] = []
    @State private var sheet: RootSheet?
    @State private var errorMessage: String?

    var body: some View {
        NavigationStack(path: $path) {
            LibraryScreen(onOpen: { path.append($0.id) },
                          onNewPuzzle: { sheet = .setup(.blank()) },
                          onImportPuzzle: { sheet = .importer })
                .navigationDestination(for: UUID.self) { id in
                    PuzzleHost(puzzleID: id)
                }
        }
        .sheet(item: $sheet) { sheet in
            switch sheet {
            case .setup(let draft):
                PuzzleSetupScreen(draft: draft,
                                  onSave: { saved in
                                      let record = try PuzzleStore(context: modelContext).createGridPuzzle(from: saved)
                                      self.sheet = nil
                                      path.append(record.id)
                                  },
                                  onCancel: { self.sheet = nil })
                    .presentationSizing(.page)
            case .importer:
                ImportPuzzleScreen(onFinish: { draft in self.sheet = .setup(draft) },
                                   onCancel: { self.sheet = nil })
                    .presentationSizing(.page)
            }
        }
    }
}

/// The sheets `RootView` can show.
private enum RootSheet: Identifiable {
    case setup(PuzzleDraft)
    case importer

    var id: String {
        switch self {
        case .setup: "setup"
        case .importer: "importer"
        }
    }
}

/// Opens one saved puzzle by id and shows its screen, or says why it can't.
private struct PuzzleHost: View {
    let puzzleID: UUID
    @Environment(\.modelContext) private var modelContext
    @State private var session: GridPuzzleSession?
    @State private var failure: String?

    var body: some View {
        Group {
            if let session {
                GridPuzzleScreen(session: session)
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
            session = try GridPuzzleSession(record: record, context: modelContext)
        } catch {
            failure = error.localizedDescription
        }
    }
}
