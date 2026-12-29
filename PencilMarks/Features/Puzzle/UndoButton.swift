// The button that takes back marks.

import SwiftUI

/// Shows which squares the last change was to, and with the next tap takes it back. In between it is
/// as red as the outlines on those squares, and the only control that is on. Off when there is nothing to take back.
struct UndoButton: View {
    let session: GridPuzzleSession
    let nextUndo: UndoPreview
    @Environment(\.areControlsOff) private var isOff

    var body: some View {
        let isReady = nextUndo.isReady
        Button { nextUndo.tap(in: session) } label: {
            ControlLabel(title: "Undo", symbol: "arrow.uturn.backward", isLarge: false)
                .foregroundStyle(isReady ? PageColor.undoText : session.canUndo ? PageColor.link : PageColor.quietText)
                .controlBackground(isReady ? PageColor.undo : PageColor.card, isLarge: false)
                .environment(\.areControlsOff, isOff && !isReady)
        }
        .buttonStyle(ControlButtonStyle())
        .disabled(!session.canUndo || (isOff && !isReady))
        .changesPuzzle(session)
        .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { nextUndo.button = $0 }
        .accessibilityLabel("Undo")
        .accessibilityAddTraits(isReady ? .isSelected : [])
        .accessibilityHint(isReady ? "Takes it back" : "Shows what it would change. Tap again to do it.")
    }
}
