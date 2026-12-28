// The one button a status message can have.

import SwiftUI

/// Does what the message offers. Clearing wrong matches asks first, since
/// it can't be taken back.
struct OfferButton: View {
    let session: GridPuzzleSession
    let offer: PuzzleOffer
    /// How the button looks when it isn't the main thing to do.
    let kind: PageButtonStyle.Kind
    let isWide: Bool

    @State private var isConfirming = false

    var body: some View {
        Button(offer.title) {
            if offer == .clearWrongMatches { isConfirming = true } else { session.accept(offer) }
        }
        .buttonStyle(PageButtonStyle(kind: offer == .checkMarks || offer == .markAsFinished ? .solid : kind,
                                     isWide: isWide))
        // What was offered before the puzzle could only be looked at.
        .changesPuzzle(session)
        .alert("Clear the wrong matches?", isPresented: $isConfirming) {
            Button("Clear Them", role: .destructive) { session.accept(offer) }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("The crosses that came with them are cleared too. Undo brings them back.")
        }
    }
}
