// The "Choose from Series" sheet for one category: pick one of the series'
// lists, then tick the names to use.

import SwiftUI

/// Shows a series' lists, then the names of the chosen list with ticks.
/// Hands the ticks back on Done; changes nothing itself.
struct SeriesPickerScreen: View {
    private let seriesName: String
    /// The lists this category can use.
    private let lists: [SeriesList]
    /// Every list of the series, to tell typed names from the series' own.
    private let seriesLists: [SeriesList]
    private let category: Int
    private let draft: PuzzleDraft
    private let onDone: (SeriesPicker) -> Void
    private let onCancel: () -> Void

    /// Nil while the person is choosing a list.
    @State private var picker: SeriesPicker?

    /// Opens on the names of the list the category already uses, or of the
    /// only list there is; otherwise on the lists.
    init(seriesName: String, lists: [SeriesList], of seriesLists: [SeriesList], category: Int, in draft: PuzzleDraft,
         onDone: @escaping (SeriesPicker) -> Void, onCancel: @escaping () -> Void) {
        self.seriesName = seriesName
        self.lists = lists
        self.seriesLists = seriesLists
        self.category = category
        self.draft = draft
        self.onDone = onDone
        self.onCancel = onCancel
        let current = draft.categories.indices.contains(category)
            ? lists.first { $0.name.nameKey == draft.categories[category].name.nameKey }
            : nil
        let first = current ?? (lists.count == 1 ? lists.first : nil)
        _picker = State(initialValue: first.map {
            SeriesPicker(list: $0, of: seriesLists, category: category, in: draft)
        })
    }

    var body: some View {
        NavigationStack {
            // One list whose rows change, so the bar and the sheet stay put.
            List {
                if let picker {
                    chosenListSection(picker)
                    namesSection(picker)
                    extrasSection(picker)
                } else {
                    listsSection
                }
            }
            .navigationTitle("Choose Names")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel", action: onCancel)
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") {
                        if let picker { onDone(picker) }
                    }
                    .disabled(picker == nil)
                }
            }
        }
        // Closed only by Cancel or Done. A swipe, or on an iPad a touch
        // beside the sheet, could close it as a list was being chosen.
        .interactiveDismissDisabled()
    }

    private var listsSection: some View {
        Section {
            ForEach(lists) { list in
                Button {
                    picker = SeriesPicker(list: list, of: seriesLists, category: category, in: draft)
                } label: {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(list.name).foregroundStyle(Color.primary)
                        // A named colour: a plain "secondary" inside a button is a pale tint.
                        Text(SetupWording.nameCount(list.items.count)).font(.footnote)
                            .foregroundStyle(Color.secondary)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
        } header: {
            Text("Choose a list from \(seriesName)").textCase(nil)
        }
    }

    private func chosenListSection(_ picker: SeriesPicker) -> some View {
        Section {
            VStack(alignment: .leading, spacing: 2) {
                Text("List").font(.footnote).foregroundStyle(.secondary)
                Text(picker.list.name).font(.headline)
            }
            .accessibilityElement(children: .combine)
            if lists.count > 1 {
                Button("Choose Another List") { self.picker = nil }
            }
        } footer: {
            Text("The category will be called \(picker.list.name).")
        }
    }

    private func namesSection(_ picker: SeriesPicker) -> some View {
        Section {
            if picker.list.items.isEmpty {
                Text("This list has no names yet. Type them in the puzzle and they are added when you save.")
                    .foregroundStyle(.secondary)
            } else {
                // Always present, so the names below never move.
                SeriesPickerShortcuts(picker: $picker)
            }
            ForEach(picker.list.items, id: \.self) { name in
                SeriesPickerRow(name: name, picker: $picker)
            }
        } header: {
            Text(picker.header).textCase(nil)
        } footer: {
            // Always present, so the rows don't jump when the last name is chosen.
            Text(SetupWording.pickerFooter(isFull: picker.chosenCount >= picker.limit))
        }
    }

    @ViewBuilder
    private func extrasSection(_ picker: SeriesPicker) -> some View {
        if !picker.extras.isEmpty {
            Section {
                ForEach(picker.extras, id: \.self) { name in
                    SeriesPickerRow(name: name, picker: $picker)
                }
            } header: {
                Text("Not in the series yet").textCase(nil)
            } footer: {
                Text("Names you typed. Ticked ones stay in the puzzle and are added to the series when you save.")
            }
        }
    }
}

/// The buttons that tick many names at once: all of the list (or as many
/// as the category takes), and none. Side by side, or one above the other
/// when the words need the width.
private struct SeriesPickerShortcuts: View {
    @Binding var picker: SeriesPicker?

    var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 24) { buttons }
            VStack(alignment: .leading, spacing: 16) { buttons }
        }
        // Borderless, so each button takes its own taps inside the one row.
        .buttonStyle(.borderless)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    @ViewBuilder private var buttons: some View {
        Button(picker?.chooseAllLabel ?? "Choose All") { picker?.chooseAll() }
            .disabled(picker?.canChooseAll != true)
        Button("Choose None") { picker?.clearList() }
            .disabled(picker?.canClearList != true)
            .accessibilityHint("Unticks every name in the list")
    }
}

/// One name with its tick. The whole row is the button and the name wraps.
private struct SeriesPickerRow: View {
    let name: String
    @Binding var picker: SeriesPicker?

    var body: some View {
        let isTicked = picker?.isTicked(name) ?? false
        let canToggle = picker?.canToggle(name) ?? false
        Button {
            picker?.toggle(name)
        } label: {
            HStack(alignment: .firstTextBaseline, spacing: 12) {
                Image(systemName: isTicked ? "checkmark.circle.fill" : "circle")
                    .foregroundStyle(isTicked ? Color.accentColor : Color.secondary)
                Text(name)
                    .foregroundStyle(canToggle ? Color.primary : Color.secondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .contentShape(Rectangle())
        }
        .disabled(!canToggle)
        .accessibilityLabel(name)
        .accessibilityAddTraits(isTicked ? .isSelected : [])
        .accessibilityHint(canToggle ? "" : "Untick another name first")
    }
}
