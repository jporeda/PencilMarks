// The page with the table of matches, which one category leads. A row at the bottom goes to the others.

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
            CategoryHeading(categories: categories, index: lead)
            MatchesTable(session: session, lead: lead, onOpen: onClose)
                // Every table starts at its first row and column.
                .id(lead)
            CategorySteps(categories: categories, index: $lead, onClose: onClose)
        }
        .accessibilityAction(.escape, onClose)
    }
}
