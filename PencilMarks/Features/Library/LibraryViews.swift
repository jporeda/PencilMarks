// The first row of the home screen: Random.

import SwiftUI

/// The first row: makes a new puzzle.
struct RandomPuzzleRow: View {
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 12) {
                Image(systemName: "dice.fill")
                    .font(.title2)
                    .foregroundStyle(.tint)
                VStack(alignment: .leading, spacing: 4) {
                    Text("Random").font(.headline)
                    Text("A new puzzle, made for you")
                        .font(.subheadline)
                        .foregroundStyle(Color.primary.opacity(0.75))
                }
                .foregroundStyle(Color.primary)
                .multilineTextAlignment(.leading)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .contentShape(.rect)
        }
        .accessibilityLabel("Random")
        .accessibilityHint("Makes a new puzzle for you")
    }
}
