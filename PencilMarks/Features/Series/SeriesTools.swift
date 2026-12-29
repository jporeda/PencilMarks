// What stands over a series' puzzles: New Folder, Sort and Select.

import SwiftUI

/// Three equal buttons beside each other, or under each other at the largest text sizes.
struct SeriesToolButtons: View {
    /// An archived series can only be sorted.
    let isArchived: Bool
    @Binding var sort: PuzzleSort
    @Binding var showsFolders: Bool
    let onNewFolder: () -> Void
    let onSelect: () -> Void

    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        let layout = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(spacing: 8)) : AnyLayout(HStackLayout(spacing: 8))
        layout {
            if !isArchived { button("New Folder", symbol: "folder.badge.plus", action: onNewFolder) }
            Menu {
                Picker("Sort puzzles by", selection: $sort) {
                    ForEach(PuzzleSort.allCases, id: \.self) { Text($0.title).tag($0) }
                }
                .pickerStyle(.inline)
                Divider()
                Toggle("Show Folders", isOn: $showsFolders)
            } label: {
                SeriesToolLabel(title: "Sort", symbol: "arrow.up.arrow.down")
            }
            .accessibilityLabel("Sort")
            .accessibilityValue(sort.title)
            if !isArchived { button("Select", symbol: "checkmark.circle", action: onSelect) }
        }
        .buttonStyle(.plain)
        // As tall as the tallest, when words wrap.
        .fixedSize(horizontal: false, vertical: true)
    }

    private func button(_ title: String, symbol: String, action: @escaping () -> Void) -> some View {
        Button(action: action) { SeriesToolLabel(title: title, symbol: symbol) }.accessibilityLabel(title)
    }
}

/// The words of one button. The symbol goes when there is no room for both.
private struct SeriesToolLabel: View {
    let title: String
    let symbol: String
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        ViewThatFits(in: .horizontal) {
            if !typeSize.isAccessibilitySize {
                HStack(spacing: 5) {
                    // Heard as well, a tick would make Select sound selected.
                    Image(systemName: symbol).accessibilityHidden(true)
                    Text(title)
                }
                .fixedSize()
            }
            Text(title).multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
        }
        .font(typeSize.isAccessibilitySize ? .body.weight(.semibold) : .subheadline.weight(.semibold))
        .foregroundStyle(PageColor.link)
        .padding(.horizontal, 4)
        .padding(.vertical, 6)
        .frame(maxWidth: .infinity, minHeight: 44, maxHeight: .infinity)
        .background(PageColor.card, in: .rect(cornerRadius: Corner.seriesTool))
        .contentShape(.rect)
        .dynamicTypeSize(...DynamicTypeSize.accessibility3)
    }
}
