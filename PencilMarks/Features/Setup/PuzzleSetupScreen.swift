// The form for typing in a new logic grid puzzle, or checking an imported one.

import SwiftData
import SwiftUI

/// Edits a `PuzzleDraft` and hands it back when the person saves, with the
/// series chosen for it when the caller takes one.
struct PuzzleSetupScreen: View {
    /// Saves the finished draft, in the series if there is one; throws
    /// with a message for the person when it can't.
    private let onSave: (PuzzleDraft, SeriesRecord?) throws -> Void
    private let onCancel: () -> Void
    /// Whether the Series row is shown. The saved series are read from
    /// the environment's model context only when it is.
    private let offersSeries: Bool
    /// The series the form opens on; nil for the last one saved in.
    private let seriesID: UUID?
    /// Where the series of the last saved puzzle is remembered.
    private let lastSeries: LastSeries

    @Environment(\.modelContext) private var modelContext
    @State private var form: SetupForm
    @State private var series = SetupSeries()
    /// Set once the saved series are read, so the remembered series is
    /// only chosen as the form opens, never over the person's own choice.
    @State private var hasLoadedSeries = false
    /// The category whose page is open.
    @State private var openCategory: Int?
    /// A name typed on that page and not added yet.
    @State private var unfinishedName = ""
    @State private var isImportingClues = false
    @FocusState private var focus: SetupField?
    @State private var isAskingToDiscard = false
    @State private var saveFailure: String?
    /// Set once saved, so a second tap while the sheet closes can't save twice.
    @State private var hasSaved = false

    /// A setup form with the Series row. `onSave` gets the chosen series,
    /// to pass to `PuzzleStore.createGridPuzzle(from:in:)`; a new series
    /// has been saved by then, and is deleted again if `onSave` throws.
    /// The form opens on `seriesID`, or else on the series in
    /// `lastSeries`, and a save updates that.
    init(draft: PuzzleDraft, seriesID: UUID? = nil, lastSeries: LastSeries = LastSeries(),
         onSave: @escaping (PuzzleDraft, SeriesRecord?) throws -> Void,
         onCancel: @escaping () -> Void) {
        _form = State(initialValue: SetupForm(draft: draft))
        self.seriesID = seriesID
        self.lastSeries = lastSeries
        self.onSave = onSave
        self.onCancel = onCancel
        offersSeries = true
    }

    /// A setup form without the Series row, for a caller that saves the
    /// puzzle in no series.
    init(draft: PuzzleDraft, onSave: @escaping (PuzzleDraft) throws -> Void,
         onCancel: @escaping () -> Void) {
        _form = State(initialValue: SetupForm(draft: draft))
        self.onSave = { draft, _ in try onSave(draft) }
        self.onCancel = onCancel
        seriesID = nil
        lastSeries = LastSeries()
        offersSeries = false
    }

    var body: some View {
        NavigationStack {
            fields
                .navigationTitle("New Puzzle")
                .navigationBarTitleDisplayMode(.inline)
                .navigationDestination(item: $openCategory) { category in
                    SetupCategoryPage(form: $form, series: $series, category: category, unfinishedName: $unfinishedName) {
                        openCategory = category + 1 < form.categoryCount ? category + 1 : nil
                    }
                    .id(category)
                }
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button("Cancel", action: cancel)
                    }
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Save", action: save)
                            .disabled(!form.draft.problems.isEmpty || seriesProblem != nil || hasSaved)
                    }
                }
                .alert("Discard this puzzle?", isPresented: $isAskingToDiscard) {
                    Button("Discard", role: .destructive, action: onCancel)
                    Button("Keep Editing", role: .cancel) {}
                } message: {
                    Text("What you've entered will be lost.")
                }
        }
        .sheet(isPresented: $isImportingClues) {
            ImportPuzzleScreen(purpose: .clues, onFinish: { read in
                form.addClues(read.clueTexts)
                isImportingClues = false
            }, onCancel: { isImportingClues = false })
                .presentationSizing(.page)
        }
        .onChange(of: openCategory) { left, _ in
            if let left, let list = series.list(for: left, in: form.draft) {
                var picker = SeriesPicker(list: list, category: left, in: form.draft)
                if picker.add(unfinishedName) == nil { picker.apply(to: &form, category: left) }
            }
            unfinishedName = ""
        }
        .task { loadSeries() }
        .onChange(of: series.choice) {
            if let left = series.seriesLeft() { form.leave(left, for: series.selected) }
        }
        .alert("The puzzle couldn't be saved", isPresented: isShowingSaveFailure) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(saveFailure ?? "")
        }
        .interactiveDismissDisabled(hasContent)
    }

    private func open(_ category: Int) {
        focus = nil
        openCategory = category
    }

    private var fields: some View {
        Form {
            if offersSeries {
                SetupSeriesSection(series: $series, focus: $focus)
            }
            Section {
                SetupNameField(prompt: "Puzzle name", accessibilityName: "Puzzle name",
                               text: $form.title, field: .title, focus: $focus) {
                    open(0)
                }
            } footer: {
                // Just under the Save button. Always present, so the form doesn't jump.
                Text(status)
            }
            SetupSizeSection(form: $form)
            SetupCategoriesSection(form: form, onOpen: open)
            SetupCluesSection(form: $form, focus: $focus, status: status) {
                focus = nil
                isImportingClues = true
            }
        }
        .scrollDismissesKeyboard(.interactively)
    }

    /// The first thing still to fix, or that there is nothing left.
    private var status: String {
        if let seriesProblem { return "Before you can save: \(seriesProblem)" }
        let draft = form.draft
        guard let problem = draft.problems.first else { return "Ready to save." }
        return "Before you can save: \(SetupWording.message(for: problem, in: draft))"
    }

    /// What the chosen series stops the puzzle being saved for, in words, or nil.
    private var seriesProblem: String? { series.problemMessage(for: form.draft) }

    private var isShowingSaveFailure: Binding<Bool> {
        Binding { saveFailure != nil } set: { if !$0 { saveFailure = nil } }
    }

    /// Whether the person would lose something by throwing the form away.
    private var hasContent: Bool { form.hasContent || series.hasContent }

    private func cancel() {
        guard hasContent else {
            onCancel()
            return
        }
        focus = nil
        isAskingToDiscard = true
    }

    private func save() {
        guard !hasSaved else { return }
        let store = PuzzleStore(context: modelContext)
        var created: SeriesRecord?
        do {
            var record: SeriesRecord?
            switch series.choice {
            case .none:
                break
            case .existing(let id):
                record = try store.allSeries().first { $0.id == id }
                if record == nil {
                    throw PuzzleStoreError(message: "The series you chose isn't saved any more. "
                        + "Choose another series, or None, and save again.")
                }
            case .new:
                created = try store.createSeries(named: series.newName)
                record = created
            }
            try onSave(form.draft, record)
            hasSaved = true
            if offersSeries { lastSeries.remember(record?.id) }
        } catch {
            // The puzzle was not saved, so its new series must not stay behind empty.
            if let created { try? store.discardNewSeries(created) }
            focus = nil
            saveFailure = error.localizedDescription
        }
    }
}

// MARK: Series

private extension PuzzleSetupScreen {
    /// Reads the saved series for the Series row. A series whose lists
    /// can't be read is left out, and if the store itself can't be read
    /// the row offers only None and New Series. Neither is reported here:
    /// the puzzle can still be typed and saved in no series, and a store
    /// that is broken says so when the puzzle is saved.
    func loadSeries() {
        guard offersSeries else { return }
        let records = (try? PuzzleStore(context: modelContext).allSeries()) ?? []
        series.all = records.filter { $0.archivedAt == nil }.compactMap { try? $0.series() }
        series.archivedNames = records.filter { $0.archivedAt != nil }.map(\.title)
        if !hasLoadedSeries {
            hasLoadedSeries = true
            series.start(with: seriesID ?? lastSeries.id)
        }
    }
}
