// The sheet that makes a puzzle from a series: choose which of its
// categories to use and how many items of each.

import SwiftUI

/// `onMade` gets the saved puzzle; the caller closes the sheet and opens it.
struct MakeSeriesPuzzleScreen: View {
    let record: SeriesRecord
    let onMade: (PuzzleRecord) -> Void
    let onCancel: () -> Void

    @State private var form: SeriesPuzzleForm

    init(record: SeriesRecord, series: PuzzleSeries, onMade: @escaping (PuzzleRecord) -> Void,
         onCancel: @escaping () -> Void) {
        self.record = record
        self.onMade = onMade
        self.onCancel = onCancel
        _form = State(initialValue: SeriesPuzzleForm(series: series))
    }

    var body: some View {
        MakeSheet(title: "New Puzzle", isReady: form.isReady, generate: { seed in
            let request = form.request(seed: seed)
            return { try PuzzleGenerator.generate(request) }
        }, save: { store, puzzle in
            try store.createMadePuzzle(from: puzzle, in: record)
        }, onMade: onMade, onCancel: onCancel) {
            Section {
                ForEach(form.series.lists) { list in
                    MakeCategoryRow(list: list, isChosen: form.chosen.contains(list.id)) { form.toggle(list) }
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
            } footer: {
                VStack(alignment: .leading, spacing: 4) {
                    if let limit = form.itemLimitText { Text(limit) }
                    Text("The items are picked at random.")
                }
            }
        }
    }
}

/// One category, ticked when chosen. Its name wraps and is never cut off.
private struct MakeCategoryRow: View {
    let list: SeriesList
    let isChosen: Bool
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
        SeriesPuzzleForm.isUsable(list) ? list.itemCountText
            : "\(list.itemCountText), needs \(GridDefinition.itemCountRange.lowerBound)"
    }
}
