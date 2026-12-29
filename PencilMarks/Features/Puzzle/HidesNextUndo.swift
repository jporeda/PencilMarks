// What ends the showing of what Undo would change, besides Undo itself.

import SwiftUI

/// A tap anywhere else cancels it, and does nothing more, as every other control is off meanwhile. It also ends when
/// the last step or the page changes without the person, as by another device, and when the app is left.
struct HidesNextUndo: ViewModifier {
    private struct Doing: Equatable {
        var steps: Int
        var last: GridChange?
        var page: PuzzlePage?
        var isLocked: Bool
    }

    let session: GridPuzzleSession
    let nextUndo: UndoPreview
    /// The squares are told of the tap that canceled, as they take their touches from no one else.
    let touch: BoardTouch
    let page: PuzzlePage?
    @Environment(\.scenePhase) private var phase

    func body(content: Content) -> some View {
        content
            .background {
                TapWatcher { [nextUndo, touch] tap in
                    guard nextUndo.isReady, !nextUndo.button.contains(tap.point) else { return false }
                    nextUndo.cancel()
                    touch.canceled = tap
                    return true
                }
            }
            .onChange(of: doing) { nextUndo.hide() }
            .onChange(of: phase) { if phase == .background { nextUndo.hide() } }
    }

    private var doing: Doing {
        Doing(steps: session.work.undoStack.count, last: session.work.undoStack.last, page: page, isLocked: session.lock != nil)
    }
}
