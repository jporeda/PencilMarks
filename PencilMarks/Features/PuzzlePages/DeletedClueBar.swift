// The bar that offers to bring a deleted clue back, under a list of clues.

import SwiftUI

/// "Clue 7 deleted." with "Bring It Back", right after a clue was deleted.
struct DeletedClueBar: View {
    let session: GridPuzzleSession

    var body: some View {
        if let status = session.status, let offer = status.offer, offer == .bringBackClue {
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 12) {
                    Text(status.text)
                    Spacer(minLength: 0)
                    bringBack(offer)
                }
                VStack(alignment: .leading, spacing: 8) {
                    Text(status.text).fixedSize(horizontal: false, vertical: true)
                    bringBack(offer)
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 8)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(PageColor.card)
            .overlay(alignment: .top) { Divider() }
        }
    }

    private func bringBack(_ offer: PuzzleOffer) -> some View {
        Button(offer.title) { session.accept(offer) }
            .buttonStyle(PageButtonStyle(kind: .soft, isWide: false))
            .changesPuzzle(session)
    }
}
