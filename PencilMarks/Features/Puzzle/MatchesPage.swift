// The page with the table of matches: a button for each category over it, and a row at the bottom that goes through them.

import SwiftUI

/// Opens from Matches under the grid, with the puzzle's first category at the side of the table.
struct MatchesPage: View {
    let session: GridPuzzleSession
    let onClose: () -> Void

    /// The category whose items are down the side.
    @State private var lead = 0

    var body: some View {
        let categories = session.definition.categories
        VStack(spacing: 0) {
            CategoryButtons(names: categories.map(\.name), chosen: $lead)
            MatchesTable(session: session, lead: lead, onOpen: onClose)
                // Every table starts at its first row and column.
                .id(lead)
            CategorySteps(categories: categories, index: $lead, onClose: onClose)
        }
        .accessibilityAction(.escape, onClose)
    }
}

/// One button for each category, the chosen one filled. `CategoryButtonsLayout` puts them in rows.
private struct CategoryButtons: View {
    let names: [String]
    @Binding var chosen: Int
    @State private var width: CGFloat = 343

    var body: some View {
        let layout = CategoryButtonsLayout(names, width: width)
        VStack(spacing: CategoryButtonsLayout.gap) {
            ForEach(layout.rows, id: \.lowerBound) { row in
                HStack(spacing: CategoryButtonsLayout.gap) {
                    ForEach(row, id: \.self) { index in button(index, layout) }
                }
            }
        }
        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
        // In line with the table.
        .padding(.horizontal, 8)
        .padding(.top, 8)
        .padding(.bottom, 12)
    }

    private func button(_ index: Int, _ layout: CategoryButtonsLayout) -> some View {
        let isChosen = index == chosen, shape = RoundedRectangle(cornerRadius: Corner.pageButton)
        return Button { chosen = index } label: {
            Text(names[index])
                .font(Font(MatchesFont.font(size: layout.letters, isNarrow: layout.isNarrow, weight: .semibold)))
                .lineLimit(MatchesLayout.mostLines)
                // Only for a name longer than any that is promised to show whole.
                .minimumScaleFactor(0.7)
                .multilineTextAlignment(.center)
                .foregroundStyle(isChosen ? PageColor.solidText : PageColor.link)
                .padding(.horizontal, CategoryButtonsLayout.beside)
                .frame(maxWidth: .infinity)
                .frame(height: CategoryButtonsLayout.height)
                .background(isChosen ? PageColor.solid : PageColor.card, in: shape)
                .contentShape(shape)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(names[index])
        .accessibilityHint("Puts its names down the side")
        .accessibilityAddTraits(isChosen ? .isSelected : [])
    }
}
