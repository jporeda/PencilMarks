// The rows for a series' categories: one for each category with its count,
// one for each suggestion, and the one that adds another.

import SwiftUI

/// A row for each category, which opens it. Swipe left to delete it.
struct CategoryRows: View {
    let lists: [SeriesList]
    /// Whether to say which categories have enough items for a puzzle.
    let showsReadiness: Bool
    let onOpen: (SeriesList) -> Void
    let onRemove: (SeriesList) -> Void

    var body: some View {
        ForEach(lists) { list in
            Button { onOpen(list) } label: { CategoryRow(list: list, showsReadiness: showsReadiness) }
                .tint(.primary)
                .accessibilityLabel("Category: \(list.name)")
                .accessibilityValue(CategoryRow.spokenDetail(of: list, showsReadiness: showsReadiness))
                .contextMenu {
                    Button("Delete", systemImage: "trash", role: .destructive) { onRemove(list) }
                }
                // Not a destructive role: that removes the row before the person answers.
                .swipeActions(edge: .trailing, allowsFullSwipe: false) {
                    Button("Delete", systemImage: "trash") { onRemove(list) }
                        .tint(PageColor.deleteSwipe)
                }
        }
    }
}

/// A category's name and how many items it has: "People (5 items)". While the series is being set up, also whether
/// they are enough for a puzzle.
struct CategoryRow: View {
    let list: SeriesList
    let showsReadiness: Bool

    var body: some View {
        HStack(spacing: 8) {
            VStack(alignment: .leading, spacing: 4) {
                Text("\(list.name) (\(list.itemCountText))").font(.body).foregroundStyle(.primary)
                if showsReadiness { readiness }
            }
            .multilineTextAlignment(.leading)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
            RowChevron()
        }
        .frame(minHeight: 32)
        .contentShape(.rect)
    }

    @ViewBuilder private var readiness: some View {
        if let missing = SeriesSetupGuide.missingText(of: list) {
            Text(missing).quietText()
        } else {
            HStack(spacing: 4) {
                Image(systemName: "checkmark.circle")
                Text("Ready").fontWeight(.semibold)
            }
            .font(.subheadline)
            .foregroundStyle(PageColor.ready)
        }
    }

    static func spokenDetail(of list: SeriesList, showsReadiness: Bool) -> String {
        guard showsReadiness else { return list.itemCountText }
        return "\(list.itemCountText). \(SeriesSetupGuide.missingText(of: list) ?? "Ready")"
    }
}

/// A category the series doesn't have yet, under a name the person can change.
struct SuggestedCategoryRow: View {
    let name: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Label {
                VStack(alignment: .leading, spacing: 4) {
                    Text(name).foregroundStyle(Color.primary)
                    Text("Suggested. You can change the name.")
                        .quietText()
                }
                .multilineTextAlignment(.leading)
                .fixedSize(horizontal: false, vertical: true)
            } icon: {
                Image(systemName: "plus")
            }
        }
        .accessibilityLabel("Add \(name)")
        .accessibilityHint("Suggested. You can change the name.")
    }
}

/// The row that adds a category under a name of the person's own.
struct AddCategoryButton: View {
    let action: () -> Void

    var body: some View { Button("Add Category", systemImage: "plus", action: action) }
}

/// The row that adds a category from a page of a book.
struct ImportCategoryButton: View {
    let action: () -> Void

    var body: some View { Button("Import or Take Photo", systemImage: "doc.viewfinder", action: action) }
}

/// A category's properties by name, or an invitation to add some.
struct PropertiesRowLabel: View {
    let list: SeriesList?
    let categoryName: String
    @AppStorage(SavedSetting.removedSuggestions) private var removed = RemovedSuggestions()
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        if let names = list?.properties.map(\.name), !names.isEmpty {
            HStack(spacing: 8) {
                Text(names.joined(separator: typeSize.isAccessibilitySize ? "\n" : ", "))
                    .foregroundStyle(Color.primary)
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
                RowChevron()
            }
            .foregroundStyle(Color.primary)
            .contentShape(.rect)
        } else {
            Label(PropertySuggestions.invitation(forCategory: categoryName, removed: removed), systemImage: "plus")
        }
    }

    static func spoken(_ list: SeriesList?) -> String {
        let names = list?.properties.map(\.name) ?? []
        return names.isEmpty ? "None yet" : names.joined(separator: ", ")
    }
}
