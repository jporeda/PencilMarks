// The pieces of the library screen: one puzzle's row, and what a person
// sees before they have any puzzles.

import SwiftUI

/// The four ways to get a puzzle into the library.
struct LibraryAddActions {
    let typeIn: () -> Void
    let importPage: () -> Void
    let trySample: () -> Void
    let makePuzzle: () -> Void
}

/// One puzzle in the list. The title and the series' name always wrap
/// and are never cut off.
struct LibraryRow: View {
    let entry: LibraryEntry

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(entry.title)
                .font(.headline)
                .foregroundStyle(.primary)
            if let seriesName = entry.seriesName {
                Text("Series: \(seriesName)")
                    .font(.subheadline)
                    .foregroundStyle(Color.primary.opacity(0.75))
            }
            Text(entry.summary)
                .font(.subheadline)
                .foregroundStyle(Color.primary.opacity(0.75))
            Text("Last worked on \(entry.updatedAt.formatted(date: .abbreviated, time: .shortened))")
                .font(.footnote)
                .foregroundStyle(Color.primary.opacity(0.75))
        }
        .multilineTextAlignment(.leading)
        .fixedSize(horizontal: false, vertical: true)
        .frame(maxWidth: .infinity, alignment: .leading)
        .contentShape(.rect)
    }
}

/// First launch: what the app is, and the four ways to start.
/// Scrolls, so nothing is lost at the largest text sizes.
struct LibraryEmptyState: View {
    let actions: LibraryAddActions

    var body: some View {
        GeometryReader { geometry in
            ScrollView {
                VStack(spacing: 16) {
                    Image(systemName: "square.grid.3x3")
                        .font(.largeTitle)
                        .foregroundStyle(.secondary)
                        .accessibilityHidden(true)
                    Text("Pencil Marks is a scratch pad for your own logic puzzles. It doesn't solve them for you.")
                        .font(.title3)
                        .multilineTextAlignment(.center)
                        .padding(.bottom, 8)
                    button("Type In a Puzzle", "keyboard", action: actions.typeIn)
                        .buttonStyle(.borderedProminent)
                    button("Scan or Import a Page", "doc.viewfinder", action: actions.importPage)
                        .buttonStyle(.bordered)
                    button("Try the Sample Puzzle", "sparkles", action: actions.trySample)
                        .buttonStyle(.bordered)
                    button("Make a Puzzle", "wand.and.stars", action: actions.makePuzzle)
                        .buttonStyle(.bordered)
                }
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: 420)
                .padding(24)
                .frame(maxWidth: .infinity, minHeight: geometry.size.height)
            }
        }
    }

    private func button(_ title: String, _ symbol: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Label(title, systemImage: symbol)
                .multilineTextAlignment(.center)
                .frame(maxWidth: .infinity)
        }
        .controlSize(.large)
    }
}
