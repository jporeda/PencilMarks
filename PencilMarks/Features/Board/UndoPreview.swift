// Undo in two taps: the first shows which squares it would change, and the second does it.

import SwiftUI

/// The step that the next tap on Undo takes back, once the first has shown it. Until then every other control is
/// off, and a tap anywhere else only cancels.
@MainActor
@Observable
final class UndoPreview {
    /// What would be taken back. Nil when nothing is shown.
    private(set) var change: GridChange?
    /// The squares that would change, which are outlined.
    private(set) var squares: [CellAddress] = []
    /// Go up with every step that is shown, and with every one that is taken back.
    private(set) var shown = 0
    private(set) var taken = 0
    /// Where the button is on the screen, as a tap there doesn't cancel.
    @ObservationIgnored var button: CGRect = .zero

    /// How many steps there were when this one was shown.
    @ObservationIgnored private var steps = 0

    var isReady: Bool { change != nil }

    /// Shows the last step of a puzzle, or takes it back if that is what shows.
    func tap(in session: GridPuzzleSession) {
        // Asked first, as it takes in what another device did.
        guard session.canChange(), let last = session.work.undoStack.last else { return hide() }
        if change == last, steps == session.work.undoStack.count {
            hide()
            session.undo()
            taken += 1
            return
        }
        (change, steps) = (last, session.work.undoStack.count)
        squares = last.net.map(\.address)
        shown += 1
        session.openSection(of: last)
    }

    /// The person did something else than tap Undo again.
    func cancel() {
        guard isReady else { return }
        hide()
        Spoken.say("Undo canceled")
    }

    /// Ends it without a word, for what isn't the person's doing.
    func hide() {
        guard change != nil else { return }
        (change, squares) = (nil, [])
    }
}

/// Red outlines on the squares that Undo would change. Thick and with nothing inside, as mistakes have a thin red
/// line, a pink square and a red corner.
struct UndoPreviewOutlines: View {
    let geometry: BoardGeometry
    let nextUndo: UndoPreview

    var body: some View {
        let line = min(5, min(geometry.square.width, geometry.square.height) * 0.2)
        ZStack(alignment: .topLeading) {
            ForEach(nextUndo.squares, id: \.self) { square in
                if let frame = geometry.hit(for: square).flatMap(geometry.frame(of:)) {
                    RoundedRectangle(cornerRadius: Corner.undoneSquare)
                        .strokeBorder(PageColor.undo, lineWidth: line)
                        .frame(width: frame.width, height: frame.height)
                        .offset(x: frame.minX, y: frame.minY)
                }
            }
        }
        .frame(width: geometry.size.width, height: geometry.size.height, alignment: .topLeading)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}
