// The buttons in the empty corner of one section's grid, over the names at
// its side and beside the names at its top: the two that are used least.

import SwiftUI

/// Which buttons the corner holds and where, for the room it has. Pure maths.
struct BoardCorner: Equatable {
    /// The size of each button.
    let button: CGSize
    /// Whether Highlight is here too, and not with the buttons at the bottom.
    let holdsHighlight: Bool
    let isStacked: Bool
    /// All of the room for buttons.
    let room: CGSize

    static let between: CGFloat = 3
    /// The space between the buttons and the names.
    static let clear: CGFloat = 3
    /// Both buttons are here only when neither side of one is smaller.
    static let least: CGFloat = 40
    /// Leaning names leave each button this much.
    static let finger: CGFloat = 44

    init(size: CGSize) {
        let room = CGSize(width: max(0, size.width - Self.clear), height: max(0, size.height - Self.clear))
        let beside = CGSize(width: (room.width - Self.between) / 2, height: room.height)
        let stacked = CGSize(width: room.width, height: (room.height - Self.between) / 2)
        self.room = room
        isStacked = min(stacked.width, stacked.height) >= min(beside.width, beside.height)
        let half = isStacked ? stacked : beside
        holdsHighlight = min(half.width, half.height) >= Self.least
        button = holdsHighlight ? half : room
    }

    /// The place of one of the buttons.
    func frame(of index: Int) -> CGRect {
        let next = CGFloat(index)
        return CGRect(origin: CGPoint(x: isStacked ? 0 : (button.width + Self.between) * next, y: isStacked ? (button.height + Self.between) * next : 0), size: button)
    }
}

extension BoardLayout {
    /// The buttons in this grid's corner, clear of the names that lean over it from both edges.
    var corner: BoardCorner {
        BoardCorner(size: CGSize(width: left - (lean?.overhang ?? 0), height: top - (sideLean?.overhang ?? 0)))
    }
}

/// The names or icons switch, and Highlight where there is room for both.
struct BoardCornerButtons: View {
    let session: GridPuzzleSession
    let corner: BoardCorner
    @Binding var labels: WholeGridLabels

    var body: some View {
        let controls: [WholeGridCorner.Control] = corner.holdsHighlight ? [.labels, .highlight] : [.labels]
        let words = SmallWords(buttons: controls.map { ($0, corner.button.width) })
        ZStack(alignment: .topLeading) {
            ForEach(Array(controls.enumerated()), id: \.element) { index, control in
                MovingSlot(corner.frame(of: index), words: words) { _ in
                    if control == .labels { LabelsSwitch(labels: $labels) } else { HighlightButton(session: session, isLarge: false) }
                }
                .modifier(MovesWithGrid(value: corner))
                .fadesWithGrid()
            }
        }
        .frame(width: corner.room.width, height: corner.room.height, alignment: .topLeading)
    }
}
