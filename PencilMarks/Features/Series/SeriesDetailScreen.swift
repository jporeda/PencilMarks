// One series: where its puzzles are made and played, and its setup, the
// categories those puzzles use.

import SwiftData
import SwiftUI

/// Guides a new series' setup, then shows its puzzles, with its categories
/// one tap away once it has some. Opening a puzzle, starting one and the
/// categories' page are passed in, so this screen does not name them.
/// Every change to the series goes through `SeriesEditor`.
struct SeriesDetailScreen: View {
    private let onOpenPuzzle: (UUID) -> Void
    private let onNewPuzzle: () -> Void
    private let onOpenCategories: () -> Void
    /// Leaves the screen once its series has been deleted.
    private let onDeleted: () -> Void

    @Environment(\.modelContext) private var modelContext
    @Query private var records: [SeriesRecord]
    @Query private var puzzles: [PuzzleRecord]
    /// The name being typed, if any.
    @State private var nameEdit: SeriesNameEdit?
    /// The category being added or changed, if any.
    @State private var categoryEdit: CategoryEdit?
    @State private var pendingPuzzleDeletion: PuzzleEntry?
    /// The category the person asked to delete.
    @State private var listPendingRemoval: SeriesList?
    /// Whether this series' finished puzzles are shown, kept on this device.
    @AppStorage private var showsFinished: Bool
    /// Whether the name at the top of the page is in view.
    @State private var showsName = true
    @State private var isConfirmingDelete = false
    @State private var errorMessage: String?

    init(seriesID: UUID, onOpenPuzzle: @escaping (UUID) -> Void, onNewPuzzle: @escaping () -> Void,
         onOpenCategories: @escaping () -> Void, onDeleted: @escaping () -> Void) {
        self.onOpenPuzzle = onOpenPuzzle
        self.onNewPuzzle = onNewPuzzle
        self.onOpenCategories = onOpenCategories
        self.onDeleted = onDeleted
        _showsFinished = AppStorage(wrappedValue: false, "showsFinished.\(seriesID.uuidString)")
        let wanted: UUID? = seriesID
        _records = Query(filter: #Predicate<SeriesRecord> { $0.id == seriesID })
        _puzzles = Query(filter: #Predicate<PuzzleRecord> { $0.seriesID == wanted })
    }

    var body: some View {
        content
            .navigationTitle("Series")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .principal) { SeriesBarTitle(name: showsName ? nil : records.first?.title) }
                if !records.isEmpty {
                    ToolbarItem(placement: .primaryAction) { optionsMenu }
                }
            }
            .sheet(item: $nameEdit) { edit in nameSheet(for: edit) }
            .alert("Delete “\(records.first?.title ?? "")”?", isPresented: $isConfirmingDelete) {
                Button("Delete", role: .destructive, action: deleteSeries)
                Button("Cancel", role: .cancel) {}
            } message: {
                Text(SeriesWording.deleteMessage)
            }
            .modifier(CategoryDialogs(series: try? records.first?.series(), edit: $categoryEdit,
                                      pendingRemoval: $listPendingRemoval))
            .modifier(PuzzleDeletionDialogs(pending: $pendingPuzzleDeletion, puzzles: puzzles))
            .background { ErrorAlert(message: $errorMessage) }
    }

    @ViewBuilder private var content: some View {
        if let record = records.first, let series = try? record.series() {
            List { sections(of: series, isSetUp: isSetUp(record, series)) }
        } else if records.isEmpty {
            ContentUnavailableView("This series can't be shown", systemImage: "square.stack",
                                   description: Text("It has been deleted."))
        } else {
            // Saved, but its lists can't be read. Deleting it is the one thing left to do.
            ContentUnavailableView {
                Label("This series can't be read", systemImage: "exclamationmark.triangle")
            } description: {
                Text(SeriesWording.unreadable)
            } actions: {
                Button("Delete Series", role: .destructive) { isConfirmingDelete = true }
            }
        }
    }

    /// While it is being set up, the guide; then its categories until it
    /// has a puzzle, and after that its puzzles.
    @ViewBuilder private func sections(of series: PuzzleSeries, isSetUp: Bool) -> some View {
        SeriesTopSection(name: series.name, onNewPuzzle: isSetUp ? onNewPuzzle : nil,
                         onNameVisible: { showsName = $0 })
        if !isSetUp {
            SeriesGuideSections(series: series, onEdit: { categoryEdit = $0 },
                                onRemove: { listPendingRemoval = $0 }, onNewPuzzle: onNewPuzzle)
        } else if puzzles.isEmpty {
            Section {
                CategoryRows(lists: series.lists, showsReadiness: false,
                             onOpen: { categoryEdit = .existing($0.id) }, onRemove: { listPendingRemoval = $0 })
                AddCategoryButton { categoryEdit = .new() }
                ImportCategoryButton { categoryEdit = .imported }
            }
        } else {
            SeriesCategoriesLink(lists: series.lists, action: onOpenCategories)
            PuzzleListSections(puzzles, folding: $showsFinished, onOpen: onOpenPuzzle,
                               onDelete: { pendingPuzzleDeletion = $0 })
        }
    }

    /// The guide goes for good once the series has been ready or had a puzzle.
    private func isSetUp(_ record: SeriesRecord, _ series: PuzzleSeries) -> Bool {
        record.isSetUp == true || !puzzles.isEmpty || SeriesSetupGuide.isReady(series)
    }

    /// Changes to the series itself, out of the way of playing.
    private var optionsMenu: some View {
        Menu("Series Options", systemImage: "ellipsis.circle") {
            Button("Rename Series", systemImage: "pencil") { nameEdit = .renameSeries }
            Button("Delete Series", systemImage: "trash", role: .destructive) { isConfirmingDelete = true }
        }
    }

    private func nameSheet(for edit: SeriesNameEdit) -> some View {
        let series = try? records.first?.series()
        return SeriesNameSheet(edit: edit, startingText: series.map(edit.startingText(in:)) ?? "") { text in
            save { try edit.apply(text, to: &$0) }
        } onClose: {
            nameEdit = nil
        }
        .presentationDetents([.medium, .large])
        .presentationSizing(.page)
    }

    /// Makes a change and saves it. Returns what went wrong, or nil.
    private func save(_ edit: (inout PuzzleSeries) throws -> Void) -> String? {
        guard let record = records.first else { return SeriesProblem.notFound.errorDescription }
        return SeriesEditor(context: modelContext).change(record, edit)
    }

    private func deleteSeries() {
        guard let record = records.first else { return }
        if let problem = SeriesEditor(context: modelContext).delete(record) {
            show("The series couldn't be deleted. \(problem)")
        } else {
            onDeleted()
        }
    }

    private func show(_ message: String) {
        Task {
            // SwiftUI drops an alert asked for while another is still closing.
            try? await Task.sleep(for: .milliseconds(500))
            errorMessage = message
        }
    }
}
