// The rows for a series' categories: one for each category with its names,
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
                        .tint(.red)
                }
        }
    }
}

/// A category's name, the names in it, and how many there are.
struct CategoryRow: View {
    let list: SeriesList
    let showsReadiness: Bool

    var body: some View {
        HStack(spacing: 8) {
            VStack(alignment: .leading, spacing: 4) {
                Text(list.name).font(.body).foregroundStyle(.primary)
                if !list.items.isEmpty { NameSummaryText(names: list.items) }
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: 10) { count }
                    VStack(alignment: .leading, spacing: 4) { count }
                }
            }
            .multilineTextAlignment(.leading)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
            RowChevron()
        }
        .contentShape(.rect)
    }

    @ViewBuilder private var count: some View {
        Text(showsReadiness ? SeriesSetupGuide.countText(of: list) : list.itemCountText)
            .font(.subheadline)
        if showsReadiness, SeriesPuzzleForm.isUsable(list) {
            HStack(spacing: 4) {
                Image(systemName: "checkmark.circle")
                Text("Ready").fontWeight(.semibold)
            }
            .font(.subheadline)
            .foregroundStyle(Color.green.mix(with: .primary, by: 0.35))
        }
    }

    static func spokenDetail(of list: SeriesList, showsReadiness: Bool) -> String {
        var parts = [showsReadiness ? SeriesSetupGuide.countText(of: list) : list.itemCountText]
        if showsReadiness, SeriesPuzzleForm.isUsable(list) { parts.append("Ready") }
        if !list.items.isEmpty { parts.append(NameSummary(list.items, inLargeText: false).spoken) }
        return parts.joined(separator: ". ")
    }
}

/// Names in gray, wrapping between names and never inside one. At the
/// largest text sizes each has a line of its own.
struct NameSummaryText: View {
    let names: [String]
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        let isLarge = typeSize.isAccessibilitySize
        let summary = NameSummary(names, inLargeText: isLarge)
        Group {
            if isLarge {
                VStack(alignment: .leading, spacing: 4) {
                    ForEach(summary.names, id: \.self) { Text($0) }
                    if let more = summary.moreText { Text(more) }
                }
            } else {
                Text(summary.line)
            }
        }
        .font(.subheadline)
        .foregroundStyle(Color.primary.opacity(0.7))
        .multilineTextAlignment(.leading)
        .fixedSize(horizontal: false, vertical: true)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(summary.spoken)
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
                        .font(.subheadline)
                        .foregroundStyle(Color.primary.opacity(0.7))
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
    @AppStorage(RemovedSuggestions.storageKey) private var removed = RemovedSuggestions()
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
