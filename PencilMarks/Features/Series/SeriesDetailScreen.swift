// One series: its name and its lists of names, and the ways to change them.

import SwiftData
import SwiftUI

/// Shows one series and lets the person rename it, edit its lists and
/// names, and delete it. Every change goes through `SeriesEditor`.
struct SeriesDetailScreen: View {
    /// Leaves the screen once its series has been deleted.
    private let onDeleted: () -> Void

    @Environment(\.modelContext) private var modelContext
    @Query private var records: [SeriesRecord]
    @Query private var puzzles: [PuzzleRecord]
    /// The name being typed, if any.
    @State private var nameEdit: SeriesNameEdit?
    /// The list waiting for the person to confirm its removal.
    @State private var listPendingRemoval: SeriesList?
    @State private var isConfirmingDelete = false
    @State private var errorMessage: String?

    init(seriesID: UUID, onDeleted: @escaping () -> Void) {
        self.onDeleted = onDeleted
        let wanted: UUID? = seriesID
        _records = Query(filter: #Predicate<SeriesRecord> { $0.id == seriesID })
        _puzzles = Query(filter: #Predicate<PuzzleRecord> { $0.seriesID == wanted })
    }

    var body: some View {
        content
            .navigationTitle("Edit Series")
            .navigationBarTitleDisplayMode(.inline)
            .sheet(item: $nameEdit) { edit in nameSheet(for: edit) }
            .alert("Delete “\(records.first?.title ?? "")”?", isPresented: $isConfirmingDelete) {
                Button("Delete", role: .destructive, action: deleteSeries)
                Button("Cancel", role: .cancel) {}
            } message: {
                Text(SeriesWording.deleteMessage)
            }
            .background { removeListAlertHost }
            .background { SeriesErrorAlert(message: $errorMessage) }
    }

    @ViewBuilder private var content: some View {
        if let record = records.first, let series = try? record.series() {
            List {
                SeriesNameSection(name: series.name, puzzleCount: puzzles.count) { nameEdit = .renameSeries }
                ForEach(series.lists) { list in
                    SeriesListSection(list: list,
                                      onEdit: { nameEdit = $0 },
                                      onRemoveItem: { index in change { try $0.removeItem(at: index, in: list.id) } },
                                      onRemoveList: { listPendingRemoval = list })
                }
                Section {
                    Button("Add a List", systemImage: "plus") { nameEdit = .addList }
                } footer: {
                    Text("A list is a group of names to choose from, such as People or Places.")
                }
                Section {
                    SeriesDestructiveButton(title: "Delete Series", systemImage: "trash") { isConfirmingDelete = true }
                }
            }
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

    private func nameSheet(for edit: SeriesNameEdit) -> some View {
        let series = try? records.first?.series()
        return SeriesNameSheet(edit: edit, startingText: series.map(edit.startingText(in:)) ?? "") { text in
            save { try edit.apply(text, to: &$0) }
        } onRemove: {
            nameEdit = nil
            change(afterClosing: true) { try edit.remove(from: &$0) }
        } onClose: {
            nameEdit = nil
        }
        .presentationDetents([.medium, .large])
        .presentationSizing(.page)
    }

    /// A separate view for this alert, so it does not compete with the delete alert.
    private var removeListAlertHost: some View {
        Color.clear.alert("Remove the list “\(listPendingRemoval?.name ?? "")”?",
                          isPresented: isAskingToRemoveList,
                          presenting: listPendingRemoval) { list in
            Button("Remove", role: .destructive) { change(afterClosing: true) { try $0.removeList(list.id) } }
            Button("Cancel", role: .cancel) {}
        } message: { _ in
            Text("The list and the names in it leave the series. Puzzles you have already saved keep their names.")
        }
    }

    private var isAskingToRemoveList: Binding<Bool> {
        Binding { listPendingRemoval != nil } set: { if !$0 { listPendingRemoval = nil } }
    }

    /// Makes a change and saves it. Returns what went wrong, or nil.
    private func save(_ edit: (inout PuzzleSeries) throws -> Void) -> String? {
        guard let record = records.first else { return SeriesProblem.notFound.errorDescription }
        return SeriesEditor(context: modelContext).change(record, edit)
    }

    /// Makes a change and shows an alert if it fails. `afterClosing` is
    /// for a change made as a sheet or alert closes.
    private func change(afterClosing: Bool = false, _ edit: (inout PuzzleSeries) throws -> Void) {
        guard let problem = save(edit) else { return }
        show(problem, afterClosing: afterClosing)
    }

    private func deleteSeries() {
        guard let record = records.first else { return }
        if let problem = SeriesEditor(context: modelContext).delete(record) {
            show("The series couldn't be deleted. \(problem)", afterClosing: true)
        } else {
            onDeleted()
        }
    }

    private func show(_ message: String, afterClosing: Bool) {
        guard afterClosing else {
            errorMessage = message
            return
        }
        Task {
            // SwiftUI drops an alert asked for while an alert or sheet is still closing.
            try? await Task.sleep(for: .milliseconds(500))
            errorMessage = message
        }
    }
}
