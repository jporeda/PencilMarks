// The Category row of a puzzle that is in a series: which of the series'
// categories a set of labels is, or a new one.

import SwiftUI

/// A menu of the series' categories no other set of labels is using, with
/// New Category at the top.
struct SetupCategoryMenu: View {
    @Binding var form: SetupForm
    @Binding var series: SetupSeries
    let category: Int
    let focus: FocusState<SetupField?>.Binding

    var body: some View {
        Menu {
            Picker("Category", selection: choice) {
                // Above the others, so a long list never pushes it out of reach.
                Text("New Category…").tag(SetupCategoryChoice.new)
                ForEach(series.usableLists(for: category, in: form.draft)) { list in
                    Text(list.name).tag(SetupCategoryChoice.existing(list.id))
                }
            }
            .pickerStyle(.inline)
            .labelsHidden()
        } label: {
            SetupMenuRow(title: "Category", value: value)
        }
        .accessibilityLabel("Category \(category + 1)")
        .accessibilityValue(value)
    }

    private var choice: Binding<SetupCategoryChoice> {
        Binding {
            series.categoryChoice(for: category, in: form.draft)
        } set: { new in
            series.choose(new, for: category, in: &form)
            guard new == .new else { return }
            // Once the name field is there to take the keyboard.
            Task { @MainActor in focus.wrappedValue = .categoryName(category) }
        }
    }

    private var value: String {
        switch series.categoryChoice(for: category, in: form.draft) {
        case .unset: "Choose"
        case .existing: form.categoryName(category)
        case .new: "New Category"
        }
    }
}
