// The sections of the series screen: the series' name, and one per list.

import SwiftUI

/// The series' name, which wraps, and how many puzzles are in the series.
struct SeriesNameSection: View {
    let name: String
    let puzzleCount: Int
    let onRename: () -> Void

    var body: some View {
        Section {
            Button(action: onRename) {
                SeriesEditableName(name: name, font: .title3.weight(.semibold))
            }
            .tint(.primary)
            .accessibilityLabel("Series name: \(name)")
            .accessibilityHint("Renames the series")
        } footer: {
            Text(footer)
        }
    }

    private var footer: String {
        switch puzzleCount {
        case 0: "No puzzles are in this series yet."
        case 1: "1 puzzle is in this series."
        default: "\(puzzleCount) puzzles are in this series."
        }
    }
}

/// One list: its name, each name in it, and the buttons to add a name and
/// remove the list. Tapping a name opens it for changing.
struct SeriesListSection: View {
    let list: SeriesList
    let onEdit: (SeriesNameEdit) -> Void
    let onRemoveItem: (Int) -> Void
    let onRemoveList: () -> Void

    var body: some View {
        Section {
            Button { onEdit(.renameList(list.id)) } label: {
                SeriesEditableName(name: list.name, font: .headline)
            }
            .tint(.primary)
            .accessibilityLabel("List: \(list.name)")
            .accessibilityHint("Renames the list")
            ForEach(Array(list.items.enumerated()), id: \.offset) { index, item in
                Button { onEdit(.renameItem(list: list.id, index: index)) } label: {
                    SeriesEditableName(name: item, font: .body)
                }
                .tint(.primary)
                .accessibilityLabel("\(item), in \(list.name)")
                .accessibilityHint("Changes or removes the name")
                .swipeActions(edge: .trailing, allowsFullSwipe: false) {
                    Button("Remove", systemImage: "trash", role: .destructive) { onRemoveItem(index) }
                }
            }
            Button("Add a Name", systemImage: "plus") { onEdit(.addItem(list: list.id)) }
                .accessibilityLabel("Add a name to \(list.name)")
            SeriesDestructiveButton(title: "Remove List", systemImage: "trash", action: onRemoveList)
                .accessibilityLabel("Remove the list \(list.name)")
        } footer: {
            if list.items.count >= PuzzleSeries.maxItemsPerList {
                Text("This list is full. A list can have up to \(PuzzleSeries.maxItemsPerList) names, "
                     + "so new names from puzzles are not added to it.")
            }
        }
    }
}

/// A name that can be tapped to change it. It wraps and is never cut off.
struct SeriesEditableName: View {
    let name: String
    let font: Font

    var body: some View {
        HStack(spacing: 8) {
            Text(name)
                .font(font)
                .foregroundStyle(.primary)
                .multilineTextAlignment(.leading)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
            Image(systemName: "pencil")
                .foregroundStyle(.secondary)
                .accessibilityHidden(true)
        }
        .contentShape(.rect)
    }
}
