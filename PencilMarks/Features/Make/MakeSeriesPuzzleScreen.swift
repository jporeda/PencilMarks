// The sheet that makes a puzzle from a series: choose which of its
// categories to use, how many items of each, and which.

import SwiftData
import SwiftUI

/// `onMade` gets the saved puzzle; the caller closes the sheet and opens it.
/// `onUseClues` gets the chosen categories with clues read from a page, to check and save.
struct MakeSeriesPuzzleScreen: View {
    let record: SeriesRecord
    /// The folder of the series the puzzle goes in, or nil for none.
    let folderID: UUID?
    let onMade: (PuzzleRecord) -> Void
    let onUseClues: (PuzzleDraft) -> Void
    let onCancel: () -> Void

    @Query private var folders: [FolderRecord]
    @State private var form: SeriesPuzzleForm
    @State private var isImporting = false
    /// Handed on once the import is off the screen.
    @State private var imported: PuzzleDraft?

    init(record: SeriesRecord, series: PuzzleSeries, folderID: UUID? = nil, onMade: @escaping (PuzzleRecord) -> Void,
         onUseClues: @escaping (PuzzleDraft) -> Void,
         onCancel: @escaping () -> Void) {
        self.record = record
        self.folderID = folderID
        self.onMade = onMade
        self.onUseClues = onUseClues
        self.onCancel = onCancel
        _form = State(initialValue: SeriesPuzzleForm(series: series))
    }

    var body: some View {
        MakeSheet(title: "New Puzzle", isReady: form.isReady, generate: { seed in
            let request = form.request(seed: seed)
            return { try PuzzleGenerator.generate(request) }
        }, save: { store, puzzle in
            try store.createMadePuzzle(from: puzzle, in: record, folderID: folderID)
        }, onMade: onMade, onCancel: onCancel) {
            if let folderTitle {
                Label("Goes in the folder \(folderTitle)", systemImage: "folder").fixedSize(horizontal: false, vertical: true)
            }
            Section {
                ForEach(form.series.lists) { list in
                    MakeCategoryRow(list: list, isChosen: form.chosen.contains(list.id), needed: form.itemsNeeded) { form.toggle(list) }
                        .disabled(!form.canToggle(list))
                }
            } header: {
                Text("Categories")
            } footer: {
                Text(form.categoryLimitText
                     ?? "Choose \(GridDefinition.categoryCountRange.lowerBound) to "
                     + "\(GridDefinition.categoryCountRange.upperBound).")
            }
            Section {
                MakeCountStepper(label: "Items from each", value: $form.itemCount, range: form.itemCountRange)
                ForEach(form.chosenLists) { list in
                    NavigationLink { MakeItemsPage(form: $form, start: list) } label: {
                        VStack(alignment: .leading, spacing: 4) {
                            Text(list.name)
                            Text(form.itemsText(for: list)).font(.subheadline).foregroundStyle(Color.primary.opacity(0.75))
                        }
                        .fixedSize(horizontal: false, vertical: true)
                    }
                    .accessibilityLabel("Items of \(list.name)")
                    .accessibilityValue(form.itemsText(for: list))
                }
            } header: {
                Text("Items")
            } footer: {
                VStack(alignment: .leading, spacing: 4) {
                    if let limit = form.itemLimitText { Text(limit) }
                    Text("Tap a category to pick its items. The rest are picked at random.")
                }
            }
            Section {
                Button("Import or Take Photo of Clues", systemImage: "doc.viewfinder") { isImporting = true }
                    .disabled(form.chosen.isEmpty)
            } header: {
                Text("Have clues already?")
            } footer: {
                Text("For a puzzle from a book. It uses the categories chosen here and the items the clues name. You check it before it is saved.")
            }
        }
        .sheet(isPresented: $isImporting, onDismiss: {
            if let imported { onUseClues(imported) }
        }, content: {
            ImportPuzzleScreen(purpose: .clues, onFinish: { read in
                imported = form.draft(withClues: read.clueTexts)
                isImporting = false
            }, onCancel: { isImporting = false })
                .presentationSizing(.page)
        })
    }

    /// Nil for no folder, and for one that is gone or archived, which counts as none when the puzzle is saved.
    private var folderTitle: String? {
        LibraryContents(series: [], folders: folders, puzzles: []).openFolders(in: record.id).first { $0.id == folderID }?.title
    }
}

/// One category, ticked when chosen. Its name wraps and is never cut off.
private struct MakeCategoryRow: View {
    let list: SeriesList
    let isChosen: Bool
    /// How many items it needs to be chosen.
    let needed: Int
    let toggle: () -> Void
    @Environment(\.isEnabled) private var isEnabled

    var body: some View {
        Button(action: toggle) {
            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    Text(list.name).foregroundStyle(isEnabled ? Color.primary : Color.secondary)
                    Text(detail).font(.subheadline).foregroundStyle(Color.primary.opacity(0.75))
                }
                .multilineTextAlignment(.leading)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
                if isChosen {
                    Image(systemName: "checkmark").accessibilityHidden(true)
                }
            }
            .contentShape(.rect)
        }
        .accessibilityLabel(list.name)
        .accessibilityValue(detail)
        .accessibilityAddTraits(isChosen ? .isSelected : [])
    }

    private var detail: String {
        isChosen || list.items.count >= needed ? list.itemCountText : "\(list.itemCountText), needs \(needed)"
    }
}
