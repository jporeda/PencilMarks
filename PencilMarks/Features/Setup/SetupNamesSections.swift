// The names of the series category a puzzle's category is set to: tick
// them, or add new ones.

import SwiftUI

/// Puts each change in the form at once. Give it a new identity when the list changes.
struct SetupNamesSections: View {
    @Binding var form: SetupForm
    let category: Int
    /// What is in the field for a new name, which the form adds when the page is left.
    @Binding var unfinishedName: String

    @State private var picker: SeriesPicker
    /// The new name being typed.
    @State private var entry = SeriesNameEntry(text: "", keepsOpen: true)

    init(list: SeriesList, form: Binding<SetupForm>, category: Int, unfinishedName: Binding<String>) {
        _form = form
        _unfinishedName = unfinishedName
        self.category = category
        _picker = State(initialValue: SeriesPicker(list: list, category: category, in: form.wrappedValue.draft))
    }

    @ViewBuilder var body: some View {
        // On one section, since a modifier on several runs once for each.
        namesSection
            .onChange(of: picker) { _, picker in picker.apply(to: &form, category: category) }
        extrasSection
        newNameSection
            .onChange(of: entry.text) { _, text in unfinishedName = text }
    }

    private var newNameSection: some View {
        Section {
            SeriesNameField(name: "New name", text: $entry.text, submitLabel: .next, onReturn: addName)
            Button("Add New Name", systemImage: "plus", action: addName)
                .disabled(entry.text.trimmed.isEmpty)
            if let problem = entry.problem { SeriesProblemLabel(problem: problem) }
        }
    }

    private var namesSection: some View {
        Section {
            if picker.list.items.isEmpty {
                Text("This category has no saved names yet. Add new ones below.")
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
