// The "Choose Names" sheet for one category of a puzzle: tick names from
// the series category it is set to, or add new ones.

import SwiftUI

/// Shows the names of one series category with ticks, and no other
/// category's. Hands the ticks back on Done; changes nothing itself.
struct SeriesPickerScreen: View {
    private let onDone: (SeriesPicker) -> Void
    private let onCancel: () -> Void

    @State private var picker: SeriesPicker
    /// The new name being typed.
    @State private var entry = SeriesNameEntry(text: "", keepsOpen: true)

    init(list: SeriesList, category: Int, in draft: PuzzleDraft,
         onDone: @escaping (SeriesPicker) -> Void, onCancel: @escaping () -> Void) {
        self.onDone = onDone
        self.onCancel = onCancel
        _picker = State(initialValue: SeriesPicker(list: list, category: category, in: draft))
    }

    var body: some View {
        NavigationStack {
            List {
                newNameSection
                extrasSection
                namesSection
            }
            .navigationTitle("Choose Names")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel", action: onCancel)
                }
                ToolbarItem(placement: .confirmationAction) {
                    // A name still in the field is added first, so typing is not lost.
                    Button("Done") {
                        if entry.confirm({ picker.add($0) }) { onDone(picker) }
                    }
                }
            }
        }
        // Closed only by Cancel or Done. A swipe, or on an iPad a touch
        // beside the sheet, could close it as a name was being chosen.
        .interactiveDismissDisabled()
    }

    private var newNameSection: some View {
        Section {
            SeriesNameField(name: "New name", text: $entry.text, submitLabel: .next, onReturn: addName)
            Button("Add New Name", systemImage: "plus", action: addName)
                .disabled(entry.text.trimmed.isEmpty)
            if let problem = entry.problem { SeriesProblemLabel(problem: problem) }
        } header: {
            // Here rather than in the title, so a long name wraps.
            Text(picker.list.name).font(.headline).textCase(nil)
        }
    }

    private var namesSection: some View {
        Section {
            if picker.list.items.isEmpty {
                Text("This category has no saved names yet. Add new ones above.")
                    .foregroundStyle(.secondary)
            } else {
                // Always present, so the names below never move.
                SeriesPickerShortcuts(picker: $picker)
            }
            ForEach(picker.list.items, id: \.self) { name in
                SeriesPickerRow(name: name, icon: picker.list.icon(for: name), picker: $picker)
            }
        } header: {
            Text(picker.header).textCase(nil)
        } footer: {
            // Always present, so the rows don't jump when the last name is chosen.
            Text(SetupWording.pickerFooter(isFull: picker.chosenCount >= picker.limit))
        }
    }

    @ViewBuilder
    private var extrasSection: some View {
        if !picker.extras.isEmpty {
            Section {
                ForEach(picker.extras, id: \.self) { name in
                    SeriesPickerRow(name: name, icon: picker.list.icon(for: name), picker: $picker)
                }
            } header: {
                Text("Not in the series yet").textCase(nil)
            } footer: {
                Text("Ticked names stay in the puzzle and are added to the series when you save.")
            }
        }
    }

    /// Return, or Add New Name. Tells VoiceOver what came of it.
    private func addName() {
        let count = entry.added.count
        entry.submit { picker.add($0) }
        if let problem = entry.problem {
            AccessibilityNotification.Announcement(problem).post()
        } else if entry.added.count > count, let name = entry.added.last {
            AccessibilityNotification.Announcement("Added \(name)").post()
        }
    }
}

/// The buttons that tick many names at once: all of the list (or as many
/// as the category takes), and none. Side by side, or one above the other
/// when the words need the width.
private struct SeriesPickerShortcuts: View {
    @Binding var picker: SeriesPicker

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
        Button(picker.chooseAllLabel) { picker.chooseAll() }
            .disabled(!picker.canChooseAll)
        Button("Choose None") { picker.clearList() }
            .disabled(!picker.canClearList)
            .accessibilityHint("Unticks every name in the category")
    }
}

/// One name with its tick and icon. The whole row is the button and the name wraps.
struct SeriesPickerRow: View {
    let name: String
    let icon: ItemIcon
    @Binding var picker: SeriesPicker

    var body: some View {
        let isTicked = picker.isTicked(name)
        let canToggle = picker.canToggle(name)
        Button {
            picker.toggle(name)
        } label: {
            HStack(spacing: 12) {
                Image(systemName: isTicked ? "checkmark.circle.fill" : "circle")
                    .foregroundStyle(isTicked ? Color.accentColor : Color.secondary)
                ItemIconImage(icon: icon, name: name)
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
