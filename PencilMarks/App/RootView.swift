// The root of the app: the library, and the wiring from it to the setup,
// import, puzzle and series screens, so those screens never name each other.

import SwiftData
import SwiftUI
import UniformTypeIdentifiers

/// The library in a navigation stack, with the sheets and destinations it opens.
struct RootView: View {
    @Environment(\.modelContext) private var modelContext
    @State private var path: [RootRoute]
    @State private var sheet: RootSheet?
    @State private var errorMessage: String?
    @State private var isChoosingFiles = false
    /// The id of the puzzle on screen, to open it again after the system has
    /// closed the app. `AppCloseWatcher` forgets it when the person closes the app.
    @AppStorage(AppCloseWatcher.openPuzzleKey) private var openPuzzle: String?

    /// Opens on the library, or with screens already pushed onto it.
    init(path: [RootRoute] = []) {
        _path = State(initialValue: path)
    }

    var body: some View {
        NavigationStack(path: $path) {
            LibraryScreen(buildTime: BuildTime.value,
                          onOpen: { path.append(.puzzle($0.id)) },
                          onNewPuzzle: { sheet = .setup(.blank(), seriesID: nil) },
                          onImportPuzzle: { sheet = .importer(seriesID: nil) },
                          onOpenSeries: { path.append(.series($0)) },
                          onRandomPuzzle: { sheet = .make },
                          onExport: { sheet = .export },
                          onImportFiles: { isChoosingFiles = true },
                          onPrivacyPolicy: { sheet = .privacyPolicy })
                .navigationDestination(for: RootRoute.self) { route in
                    switch route {
                    case .puzzle(let id):
                        PuzzleHost(puzzleID: id, onNewPuzzle: { sheet = $0.map(RootSheet.makeInSeries) ?? .make })
                            // A puzzle that takes this one's place gets a host of its own.
                            .id(id)
                    case .series(let id):
                        SeriesDetailScreen(seriesID: id,
                                           onOpenPuzzle: { path.append(.puzzle($0)) },
                                           onNewPuzzle: { sheet = .newInSeries(id) },
                                           onOpenCategories: { path.append(.categories(id)) },
                                           onDeleted: { leaveDeletedSeries(id) })
                    case .categories(let id): CategoriesScreen(seriesID: id)
                    }
                }
        }
        .sheet(item: $sheet) { sheet in
            content(of: sheet)
                .presentationSizing(.page)
        }
        .fileImporter(isPresented: $isChoosingFiles, allowedContentTypes: [.commaSeparatedText, .tabSeparatedText, .plainText],
                      allowsMultipleSelection: true) { sheet = .importFiles(ChosenFiles(picked: $0)) }
        .onAppear(perform: reopenPuzzle)
        .onChange(of: path) { openPuzzle = RootRoute.puzzle(onScreenOf: path)?.uuidString }
    }
}

private extension RootView {
    @ViewBuilder func content(of sheet: RootSheet) -> some View {
        switch sheet {
        case .setup(let draft, let seriesID):
            PuzzleSetupScreen(draft: draft, seriesID: seriesID,
                              onSave: { saved, series in
                                  open(try PuzzleStore(context: modelContext).createGridPuzzle(from: saved, in: series))
                              },
                              onCancel: close)
        case .importer(let seriesID):
            ImportPuzzleScreen(onFinish: { self.sheet = .setup($0, seriesID: seriesID) }, onCancel: close)
        case .export: ExportScreen(onClose: close)
        case .privacyPolicy: PrivacyPolicyScreen(onClose: close)
        case .importFiles(let chosen): ImportCSVScreen(chosen: chosen, onClose: close)
        case .make:
            MakePuzzleScreen(onMade: open, onCancel: close)
        case .newInSeries(let id):
            SeriesHost(seriesID: id, onCancel: close) { _, series in
                NewPuzzleSheet(series: series,
                               onMake: { self.sheet = .makeInSeries(id) },
                               onTypeIn: { self.sheet = .setup(.blank(), seriesID: id) },
                               onImport: { self.sheet = .importer(seriesID: id) },
                               onCancel: close)
            }
            .presentationDetents([.medium, .large])
        case .makeInSeries(let id):
            SeriesHost(seriesID: id, onCancel: close) { record, series in
                MakeSeriesPuzzleScreen(record: record, series: series, onMade: open,
                                       onUseClues: { self.sheet = .setup($0, seriesID: id) }, onCancel: close)
            }
        }
    }

    func close() { sheet = nil }

    /// Goes back to the puzzle that was open, unless it is gone.
    func reopenPuzzle() {
        guard path.isEmpty, let id = openPuzzle.flatMap(UUID.init) else { return }
        let records = try? modelContext.fetch(FetchDescriptor<PuzzleRecord>(predicate: #Predicate { $0.id == id }))
        guard let puzzle = records?.first else {
            openPuzzle = nil
            return
        }
        // It opens as it was left, not by sliding in.
        withTransaction(\.disablesAnimations, true) { open(puzzle) }
    }

    /// Closes the sheet and opens the puzzle it saved. Back from there goes
    /// to the puzzle's series, or home when it is in none.
    func open(_ puzzle: PuzzleRecord) {
        sheet = nil
        path = RootRoute.path(toPuzzle: puzzle.id, in: puzzle.seriesID)
    }

    /// Goes back from a series that was just deleted on its own page.
    func leaveDeletedSeries(_ id: UUID) {
        path = RootRoute.path(path, afterDeletingSeries: id)
    }
}

/// The screens `RootView` can push onto the library.
enum RootRoute: Hashable {
    case puzzle(UUID)
    case series(UUID)
    /// The categories of the series with this id.
    case categories(UUID)

    /// How to reach a puzzle from the home screen.
    static func path(toPuzzle id: UUID, in seriesID: UUID?) -> [RootRoute] {
        (seriesID.map { [.series($0)] } ?? []) + [.puzzle(id)]
    }

    /// The puzzle that shows with these screens open, if one does.
    static func puzzle(onScreenOf path: [RootRoute]) -> UUID? {
        if case .puzzle(let id) = path.last { id } else { nil }
    }

    /// Where to be once a series has been deleted from its own page: back
    /// on the screen it was opened from.
    static func path(_ path: [RootRoute], afterDeletingSeries id: UUID) -> [RootRoute] {
        path.filter { $0 != .series(id) }
    }
}

/// The sheets `RootView` can show.
private enum RootSheet: Identifiable {
    /// The typing form, set to a series when one is given.
    case setup(PuzzleDraft, seriesID: UUID?)
    case importer(seriesID: UUID?)
    case make
    case export
    case privacyPolicy
    case importFiles(ChosenFiles)
    /// The ways to start a puzzle in a series.
    case newInSeries(UUID)
    case makeInSeries(UUID)

    var id: String {
        switch self {
        case .setup: "setup"
        case .importer: "importer"
        case .make: "make"
        case .export: "export"
        case .privacyPolicy: "privacyPolicy"
        case .importFiles(let chosen): "importFiles \(chosen.id)"
        case .newInSeries: "newInSeries"
        case .makeInSeries: "makeInSeries"
        }
    }
}

/// Finds a saved series for a sheet that needs one, or says why it can't.
private struct SeriesHost<Content: View>: View {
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
private struct PuzzleHost: View {
    let puzzleID: UUID
    /// Starts another puzzle, in the series given or in none.
    let onNewPuzzle: (UUID?) -> Void
    @Environment(\.modelContext) private var modelContext
    @State private var session: GridPuzzleSession?
    @State private var puzzle: PuzzleRecord?
    @State private var failure: String?

    var body: some View {
        Group {
            if let session, let puzzle {
                GridPuzzleScreen(session: session, puzzle: puzzle, onNewPuzzle: { onNewPuzzle(puzzle.seriesID) })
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
