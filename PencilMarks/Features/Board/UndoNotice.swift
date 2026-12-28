// Showing what Undo changed: outlines on the squares, and words for over the clue.

import Observation
import SwiftUI

/// What the last Undo changed, for as long as the screen shows it.
@MainActor
@Observable
final class UndoNotice {
    /// Goes up with every Undo.
    private(set) var count = 0
    /// The squares that changed, outlined for a while.
    private(set) var squares: [CellAddress] = []
    /// What came back, over the clue.
    private(set) var text: String?

    private static let outlined: TimeInterval = 3
    private static let fading: TimeInterval = 0.75
    private static let read: TimeInterval = 4

    /// Takes back the last step of a puzzle and shows it. Without motion the outlines go at once instead of fading.
    func undo(in session: GridPuzzleSession, withoutMotion: Bool) {
        guard let change = session.undo() else { return }
        count += 1
        // A restart was everywhere.
        squares = change.action == .restart ? [] : change.net.map(\.address)
        text = session.status?.text
        let own = count
        Task {
            let fading = withoutMotion ? 0 : Self.fading
            try? await Task.sleep(for: .seconds(Self.outlined - fading))
            guard own == count else { return }
            withAnimation(withoutMotion ? nil : .easeIn(duration: fading)) { squares = [] }
            try? await Task.sleep(for: .seconds(Self.read - Self.outlined + fading))
            if own == count { text = nil }
        }
    }

    /// The person went on with something else.
    func hide() { (squares, text) = ([], nil) }
}

/// Blue outlines on the squares that Undo changed.
struct UndoOutlines: View {
    let geometry: BoardGeometry
    let undone: UndoNotice

    var body: some View {
        ZStack(alignment: .topLeading) {
            ForEach(undone.squares, id: \.self) { square in
                if let frame = geometry.hit(for: square).flatMap(geometry.frame(of:)) {
                    RoundedRectangle(cornerRadius: 3)
                        .fill(PageColor.link.opacity(0.3))
                        .overlay { RoundedRectangle(cornerRadius: 3).strokeBorder(PageColor.link, lineWidth: 3) }
                        .frame(width: frame.width, height: frame.height)
                        .offset(x: frame.minX, y: frame.minY)
                        .transition(.opacity)
                }
            }
        }
        .frame(width: geometry.size.width, height: geometry.size.height, alignment: .topLeading)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}
