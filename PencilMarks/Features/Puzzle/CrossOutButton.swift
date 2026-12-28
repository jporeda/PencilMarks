// The button that crosses out what the matches rule out.

import SwiftUI

/// Crosses out every blank square in the rows and columns of the matches,
/// and says how many there are. Off when there are none.
struct CrossOutButton: View {
    let session: GridPuzzleSession

    var body: some View {
        let count = session.squaresRuledOut.count
        Button { session.crossOutRuledOut() } label: {
            ControlLabel(title: "Cross Out", symbol: "xmark.square", count: count, isLarge: false)
                .foregroundStyle(count > 0 ? PageColor.link : PageColor.quietText)
                .controlBackground(PageColor.card, isLarge: false)
        }
        .buttonStyle(.plain)
        .disabled(count == 0)
        .changesPuzzle(session)
        .accessibilityLabel(count == 0 ? "Cross Out" : "Cross Out \(count) \(count == 1 ? "Square" : "Squares")")
        .accessibilityInputLabels(["Cross Out"])
        .accessibilityHint("Crosses out the blank squares in the rows and columns of your matches")
    }
}
