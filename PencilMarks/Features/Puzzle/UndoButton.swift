// The button that takes back marks.

import SwiftUI

/// Takes back the last change to the marks. Off when there is none.
struct UndoButton: View {
    let session: GridPuzzleSession
    let undone: UndoNotice
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        Button { undone.undo(in: session, withoutMotion: reduceMotion) } label: {
            ControlLabel(title: "Undo", symbol: "arrow.uturn.backward", isLarge: false)
                .foregroundStyle(session.canUndo ? PageColor.link : PageColor.quietText)
                .controlBackground(PageColor.card, isLarge: false)
        }
        .buttonStyle(ControlButtonStyle())
        .disabled(!session.canUndo)
        .changesPuzzle(session)
        .accessibilityLabel("Undo")
        .accessibilityHint("Takes back your last marks")
    }
}
