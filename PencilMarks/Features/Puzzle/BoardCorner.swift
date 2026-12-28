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

    static let between: CGFloat = 3
    /// The space between the buttons and the names.
    static let clear: CGFloat = 3
    /// Both buttons are here only when neither side of one is smaller.
    static let least: CGFloat = 40

    init(size: CGSize) {
        let room = CGSize(width: max(0, size.width - Self.clear), height: max(0, size.height - Self.clear))
        let beside = CGSize(width: (room.width - Self.between) / 2, height: room.height)
        let stacked = CGSize(width: room.width, height: (room.height - Self.between) / 2)
        isStacked = min(stacked.width, stacked.height) >= min(beside.width, beside.height)
        let half = isStacked ? stacked : beside
        holdsHighlight = min(half.width, half.height) >= Self.least
        button = holdsHighlight ? half : room
    }
}

extension BoardLayout {
    /// The buttons in this grid's corner.
    var corner: BoardCorner { BoardCorner(size: CGSize(width: left, height: top)) }
}

/// The names or icons switch, and Highlight where there is room for both.
struct BoardCornerButtons: View {
    let session: GridPuzzleSession
    let corner: BoardCorner
    @Binding var labels: WholeGridLabels

    var body: some View {
        let stack = corner.isStacked ? AnyLayout(VStackLayout(spacing: BoardCorner.between))
            : AnyLayout(HStackLayout(spacing: BoardCorner.between))
        stack {
            Group {
                LabelsSwitch(labels: $labels)
                if corner.holdsHighlight { HighlightButton(session: session, isLarge: false) }
            }
            .frame(width: corner.button.width, height: corner.button.height)
        }
        .environment(\.smallWords, SmallWords(buttons: (corner.holdsHighlight ? [.names, .icons, .highlight] : [.names, .icons])
            .map { ($0, corner.button.width) }))
    }
}
