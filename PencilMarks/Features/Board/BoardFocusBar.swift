// The bar above one block opened at full size on a narrow screen: which
// two categories it pairs, the way back to the overview, and steps to
// the neighbouring blocks. On screen a block is called a "section".

import SwiftUI

/// Names the block being shown and moves between blocks. The names get a
/// row of their own whenever they don't fit beside the buttons, so they
/// are never squeezed or cut short.
struct BoardFocusBar: View {
    /// The category down the side of the block.
    let rowCategory: String
    /// The category across the top of the block.
    let columnCategory: String
    /// Which block this is, for example "Section 2 of 6".
    let position: String
    let onOverview: () -> Void
    let onPrevious: () -> Void
    let onNext: () -> Void

    var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 12) {
                overviewButton
                names
                Spacer(minLength: 0)
                steps
            }
            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    overviewButton
                    Spacer(minLength: 0)
                    steps
                }
                names
            }
            VStack(alignment: .leading, spacing: 6) {
                overviewButton
                steps
                names
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 6)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.bar)
    }

    private var overviewButton: some View {
        Button(action: onOverview) {
            Label("Whole Grid", systemImage: "square.grid.3x3")
                .fixedSize()
        }
        .buttonStyle(.bordered)
        .accessibilityHint("Shows every section of the grid")
    }

    private var names: some View {
        VStack(alignment: .leading, spacing: 2) {
            Label(rowCategory, systemImage: "arrow.down")
            Label(columnCategory, systemImage: "arrow.right")
        }
        .font(.subheadline.weight(.semibold))
        .fixedSize(horizontal: false, vertical: true)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(rowCategory) down the side, \(columnCategory) across the top")
        .accessibilityValue(position)
        .accessibilityAddTraits(.isHeader)
    }

    private var steps: some View {
        HStack(spacing: 4) {
            Button(action: onPrevious) {
                Image(systemName: "chevron.left")
                    .frame(minWidth: 32, minHeight: 36)
            }
            .accessibilityLabel("Previous section")
            Text(position)
                .font(.subheadline.monospacedDigit())
                .fixedSize()
                .accessibilityHidden(true)
            Button(action: onNext) {
                Image(systemName: "chevron.right")
                    .frame(minWidth: 32, minHeight: 36)
            }
            .accessibilityLabel("Next section")
        }
        .buttonStyle(.bordered)
    }
}
