// The categories of a new puzzle in the setup form: a button for each,
// which says what is in it and opens its page.

import SwiftUI

/// One row for each category, however many items it has.
struct SetupCategoriesSection: View {
    let form: SetupForm
    let onOpen: (Int) -> Void

    var body: some View {
        Section("Categories") {
            ForEach(0..<form.categoryCount, id: \.self) { category in
                Button { onOpen(category) } label: { row(category) }
                    .accessibilityLabel("Category \(category + 1)")
                    .accessibilityValue(spoken(category))
            }
        }
    }

    private func row(_ category: Int) -> some View {
        let name = form.categoryName(category).trimmed, items = form.itemNames(in: category)
        return HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 4) {
                Text(name.isEmpty ? "Category \(category + 1)" : name)
                    .font(.headline).foregroundStyle(Color.primary)
                if !items.isEmpty { Text(items.joined(separator: ", ")).foregroundStyle(Color.primary) }
                Text(state(category)).font(.subheadline).foregroundStyle(Color.primary.opacity(0.75))
            }
            .multilineTextAlignment(.leading)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
            Image(systemName: "chevron.right").imageScale(.small).foregroundStyle(Color.secondary)
                .accessibilityHidden(true)
        }
        .contentShape(.rect)
    }

    private func state(_ category: Int) -> String {
        form.isBlank(category) ? "Choose a category and its items"
            : "\(form.itemNames(in: category).count) of \(form.itemCount) items"
    }

    private func spoken(_ category: Int) -> String {
        ([form.categoryName(category).trimmed, state(category)] + form.itemNames(in: category))
            .filter { !$0.isEmpty }.joined(separator: ", ")
    }
}
