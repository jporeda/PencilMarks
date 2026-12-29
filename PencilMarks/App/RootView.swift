// The root of the app: the library, and the wiring from it to the setup,
// import, puzzle, series, Search and Archive screens, so those screens never name each other.

import SwiftData
import SwiftUI
import UniformTypeIdentifiers

/// The library in a navigation stack, with the sheets and destinations it opens.
struct RootView: View {
    @Environment(\.modelContext) private var modelContext
    @State private var path: [RootRoute]
    @State private var sheet: RootSheet?
    /// What the home screen's Undo bar shows.
    @State private var homeUndo: OrganizeUndo?
    @SceneStorage(SavedSetting.search) private var searchMemory: Data?
    @State private var isChoosingFiles = false
    /// The id of the puzzle on screen, to open it again after the system has
    /// closed the app. `AppCloseWatcher` forgets it when the person closes the app.
    @AppStorage(SavedSetting.openPuzzle) private var openPuzzle: String?
    /// The guided photo imports that are open or still reading. The only one the app makes.
    @State private var guided = GuidedImportHost.makeModels()
    @Environment(\.scenePhase) private var scenePhase

    /// Opens on the library, or with screens already pushed onto it.
    init(path: [RootRoute] = []) {
        _path = State(initialValue: path)
    }

    var body: some View {
        NavigationStack(path: $path) {
            LibraryScreen(buildTime: BuildTime.value, undo: $homeUndo,
                          onNewPuzzle: { sheet = .setup(.blank(), seriesID: nil) },
                          onImportPuzzle: { sheet = .importer(seriesID: nil) },
                          onRandomPuzzle: { sheet = .make },
                          onExport: { sheet = .export },
                          onImportFiles: { isChoosingFiles = true },
                          onPrivacyPolicy: { sheet = .privacyPolicy })
                .navigationDestination(for: RootRoute.self, destination: page)
        }
        .environment(\.openPlace) { open($0) }
        .sheet(item: $sheet) { sheet in
            content(of: sheet)
                .presentationSizing(.page)
        }
        .fileImporter(isPresented: $isChoosingFiles, allowedContentTypes: [.commaSeparatedText, .tabSeparatedText, .plainText],
                      allowsMultipleSelection: true) { sheet = .importFiles(ChosenFiles(picked: $0)) }
        .onAppear(perform: reopenPuzzle)
        .onChange(of: scenePhase) { _, phase in
            // The app may be ended while it is in the background.
            if phase == .background { guided.keepAllNow() }
        }
        .onChange(of: path) { old, new in
            openPuzzle = RootRoute.puzzle(onScreenOf: new)?.uuidString
            // Once Search has been left, the next one starts empty.
            if old.contains(where: \.isSearch), !new.contains(where: \.isSearch) { searchMemory = nil }
        }
    }
}

private extension RootView {
    @ViewBuilder func page(for route: RootRoute) -> some View {
        switch route {
        case .puzzle(let id, let clue, let notes):
            PuzzleHost(puzzleID: id, clueID: clue, opensNotes: notes,
                       onNewPuzzle: { sheet = $0.map { .makeInSeries($0) } ?? .make })
                // A puzzle that takes this one's place gets a host of its own.
                .id(id)
        case .series(let id, let folder):
            SeriesDetailScreen(seriesID: id, openFolderID: folder,
                               onNewPuzzle: { sheet = .newInSeries(id, folderID: $0, photos: guided.unfinished(forSeries: id)) },
                               onOpenCategories: { path.append(.categories(id)) },
                               onLeave: { leaveSeries(id, undo: $0) })
        case .categories(let id): CategoriesScreen(seriesID: id)
        case .search(let series): SearchScreen(seriesID: series, onClose: closeSearch)
        case .archive: ArchiveScreen()
        case .photos(let series, let new): AllPhotosScreen(seriesID: series, new: new)
        case .photo(let id, let series): PhotoScreen(photoID: id, seriesID: series)
        }
    }

    /// Opens a page on top of the one that shows. Back returns to that one as it was.
    func open(_ place: OrganizePlace) {
        let route = RootRoute(place)
        // A second fast tap doesn't open the same page twice.
        guard path.last != route else { return }
        // Search shows at once, so the first letter typed is not lost to a slide.
        withTransaction(\.disablesAnimations, route.isSearch || route.isNewPhoto) { path.append(route) }
    }

    func closeSearch() {
        guard path.last?.isSearch == true else { return }
        withTransaction(\.disablesAnimations, true) { _ = path.removeLast() }
    }

    @ViewBuilder func content(of sheet: RootSheet) -> some View {
        switch sheet {
        case .setup(let draft, let seriesID, let folderID):
            PuzzleSetupScreen(draft: draft, seriesID: seriesID,
                              onSave: { saved, series in
                                  open(try PuzzleStore(context: modelContext).createGridPuzzle(from: saved, in: series, folderID: folderID))
                              },
                              onCancel: close)
        case .importer(let seriesID, let folderID):
            ImportPuzzleScreen(onFinish: { self.sheet = .setup($0, seriesID: seriesID, folderID: folderID) }, onCancel: close)
        case .export: ExportScreen(onClose: close)
        case .privacyPolicy: PrivacyPolicyScreen(onClose: close)
        case .importFiles(let chosen): ImportCSVScreen(chosen: chosen, onClose: close)
        case .make:
            MakePuzzleScreen(onMade: open, onCancel: close)
        case .newInSeries(let id, let folderID, let photos):
            SeriesHost(seriesID: id, onCancel: close) { _, series in
                NewPuzzleSheet(series: series, folderID: folderID,
                               onMake: { self.sheet = .makeInSeries(id, folderID: $0) },
                               onTypeIn: { self.sheet = .setup(.blank(), seriesID: id, folderID: $0) },
                               onPhotos: { self.sheet = .photos(id, folderID: $0) },
                               onStartPhotosOver: {
                                   guided.startOver(forSeries: id, context: modelContext)
                                   self.sheet = .photos(id, folderID: $0)
                               },
                               onImport: { self.sheet = .importer(seriesID: id, folderID: $0) },
                               onCancel: close, unfinishedPhotos: photos)
            }
        case .photos(let id, let folderID):
            GuidedImportHost(models: guided, seriesID: id, folderID: folderID, onClose: close, onOpen: open)
        case .makeInSeries(let id, let folderID):
            SeriesHost(seriesID: id, onCancel: close) { record, series in
                MakeSeriesPuzzleScreen(record: record, series: series, folderID: folderID, onMade: open,
                                       onUseClues: { self.sheet = .setup($0, seriesID: id, folderID: folderID) },
                                       onCancel: close)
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

    /// Leaves the page of a series that was just archived or deleted. An
    /// archived one can be taken back on the home screen; after deleting,
    /// the person goes on where they came from, such as the Archive.
    func leaveSeries(_ id: UUID, undo: OrganizeUndo?) {
        path = undo == nil ? RootRoute.path(path, afterDeletingSeries: id) : []
        homeUndo = undo
    }
}

/// The sheets `RootView` can show.
private enum RootSheet: Identifiable {
    /// The typing form, set to a series when one is given. The puzzle goes
    /// in the folder, if it is still in that series when it is saved.
    case setup(PuzzleDraft, seriesID: UUID?, folderID: UUID? = nil)
    case importer(seriesID: UUID?, folderID: UUID? = nil)
    case make
    case export
    case privacyPolicy
    case importFiles(ChosenFiles)
    /// The ways to start a puzzle in a series. `photos` is what there is to continue with
    /// photos there, read once when the sheet is asked for.
    case newInSeries(UUID, folderID: UUID? = nil, photos: GuidedImportLoad = .none)
    case makeInSeries(UUID, folderID: UUID? = nil)
    /// The guided photo import of a series.
    case photos(UUID, folderID: UUID? = nil)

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
        case .photos: "photos"
        }
    }
}
