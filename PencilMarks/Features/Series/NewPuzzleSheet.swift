// The sheet a series' New Puzzle button opens: who makes the puzzle.

import SwiftUI

/// Three ways to start a puzzle in a series. The app can make one only
/// when the series has enough categories and items; until then that row is
/// off and says what is missing.
struct NewPuzzleSheet: View {
    let series: PuzzleSeries
    let onMake: () -> Void
    let onTypeIn: () -> Void
    let onImport: () -> Void
    let onCancel: () -> Void

    var body: some View {
        let missing = SeriesPuzzleForm.whatIsMissing(in: series)
        NavigationStack {
            List {
                NewPuzzleRow(title: "Make One for Me", symbol: "dice.fill",
                             detail: missing ?? "Uses this series' categories and writes the clues.", action: onMake)
                    .disabled(missing != nil)
                NewPuzzleRow(title: "Type In My Own", symbol: "keyboard",
                             detail: "You enter the clues.", action: onTypeIn)
                NewPuzzleRow(title: "Scan or Import a Page", symbol: "doc.viewfinder",
                             detail: "Reads a photo or a file, for you to check.", action: onImport)
            }
            .navigationTitle("New Puzzle")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel", action: onCancel) }
            }
        }
    }
}

/// One way to start, with a line about it. Both wrap.
private struct NewPuzzleRow: View {
    let title: String
    let symbol: String
    let detail: String
    let action: () -> Void
    @Environment(\.isEnabled) private var isEnabled

    var body: some View {
        Button(action: action) {
            HStack(spacing: 12) {
                Image(systemName: symbol)
                    .font(.title2)
                    .foregroundStyle(isEnabled ? AnyShapeStyle(.tint) : AnyShapeStyle(.secondary))
                    .frame(minWidth: 36)
                VStack(alignment: .leading, spacing: 4) {
                    Text(title).font(.headline)
                        .foregroundStyle(isEnabled ? Color.primary : Color.secondary)
                    Text(detail).font(.subheadline).foregroundStyle(Color.primary.opacity(0.75))
                }
                .multilineTextAlignment(.leading)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .contentShape(.rect)
        }
        .accessibilityLabel(title)
        .accessibilityHint(detail)
    }
}
