// The sections of the setup form: how big the grid is, one category's
// names, and the clues.

import SwiftUI

/// Steppers for the number of categories and of items in each.
struct SetupSizeSection: View {
    @Binding var form: SetupForm

    var body: some View {
        Section("Grid size") {
            SetupCountStepper(label: "Categories", value: form.categoryCount,
                              range: GridDefinition.categoryCountRange) {
                form.resize(categoryCount: $0, itemCount: form.itemCount)
            }
            SetupCountStepper(label: "Items in each", value: form.itemCount,
                              range: GridDefinition.itemCountRange) {
                form.resize(categoryCount: form.categoryCount, itemCount: $0)
            }
        }
    }
}

/// A labelled minus and plus. At accessibility text sizes the buttons move
/// under the label so the label has the whole width.
private struct SetupCountStepper: View {
    let label: String
    let value: Int
    let range: ClosedRange<Int>
    let onChange: (Int) -> Void
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        let layout = typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading))
            : AnyLayout(HStackLayout())
        layout {
            Text("\(label): \(value)")
                .frame(maxWidth: .infinity, alignment: .leading)
                .accessibilityHidden(true)
            // Closures rather than `in:`, so an imported count outside the
            // range is shown as it is and can be stepped back into it.
            Stepper("\(label): \(value)",
                    onIncrement: value < range.upperBound ? { onChange(value + 1) } : nil,
                    onDecrement: value > range.lowerBound ? { onChange(value - 1) } : nil)
                .labelsHidden()
        }
    }
}

/// One category's name and its items. In a series that has categories, the
/// category is chosen from a menu and its names can be chosen too.
struct SetupCategorySection: View {
    @Binding var form: SetupForm
    /// The puzzle's series. A constant with no series gives plain name fields.
    var series: Binding<SetupSeries> = .constant(SetupSeries())
    let category: Int
    let focus: FocusState<SetupField?>.Binding
    /// Return was pressed in this field; the screen moves on from it.
    let onReturn: (SetupField) -> Void
    /// Opens the names of the series category this one is set to.
    var onChooseNames: () -> Void = {}

    var body: some View {
        Section("Category \(category + 1)") {
            if series.wrappedValue.offersCategories {
                SetupCategoryMenu(form: $form, series: series, category: category, focus: focus)
            }
            if series.wrappedValue.typesName(of: category, in: form.draft) {
                field(.categoryName(category), prompt: "Category name",
                      accessibilityName: "Category \(category + 1) name",
                      text: Binding { form.categoryName(category) } set: { name in
                          series.wrappedValue.startTypingName(of: category)
                          form.setCategoryName(name, category: category)
                      })
                    .font(.headline)
            }
            if series.wrappedValue.list(for: category, in: form.draft) != nil {
                Button("Choose Names", systemImage: "list.bullet", action: onChooseNames)
                    .accessibilityLabel("Choose names from \(form.categoryName(category))")
            }
            // Positions are the identity: an item is "the third item".
            ForEach(0..<form.itemCount, id: \.self) { item in
                field(.item(category: category, item: item), prompt: "Item \(item + 1)",
                      accessibilityName: "\(SetupWording.categoryLabel(category, in: form.draft)) item \(item + 1)",
                      text: Binding { form.itemName(category: category, item: item) }
                          set: { form.setItemName($0, category: category, item: item) })
            }
        }
    }

    private func field(_ field: SetupField, prompt: String, accessibilityName: String,
                       text: Binding<String>) -> some View {
        SetupNameField(prompt: prompt, accessibilityName: accessibilityName,
                       text: text, field: field, focus: focus) {
            onReturn(field)
        }
    }
}

/// One box for typing or pasting all the clues, with a count of what was found.
struct SetupCluesSection: View {
    @Binding var form: SetupForm
    let focus: FocusState<SetupField?>.Binding
    let status: String
    @ScaledMetric private var boxHeight = 160.0

    var body: some View {
        Section {
            TextEditor(text: $form.clueText)
                .focused(focus, equals: .clues)
                .id(SetupField.clues)
                .textInputAutocapitalization(.sentences)
                .frame(minHeight: boxHeight)
                .accessibilityLabel("Clues")
                .accessibilityHint("One clue per line, or number them")
            Text(countText)
                .foregroundStyle(.secondary)
        } header: {
            Text("Clues (optional)")
        } footer: {
            VStack(alignment: .leading, spacing: 8) {
                Text("Type or paste them all here, one per line. If you number them, a clue can run over several lines.")
                Text(status)
            }
        }
    }

    private var countText: String {
        switch form.draft.clueTexts.count {
        case 0: "No clues yet"
        case 1: "1 clue found"
        case let count: "\(count) clues found"
        }
    }
}
