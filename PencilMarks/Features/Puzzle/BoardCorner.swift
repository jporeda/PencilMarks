// The button in the empty corner of one section's grid, over the names at
// its side and beside the names at its top.

import SwiftUI

/// Where the Names button is, for a corner that is free whatever shows. It takes touches up to the screen's edge
/// and the bar above, and in the space between it and the icons. Pure maths.
struct NamesButtonPlace: Equatable {
    /// What takes touches, from the screen's left edge and the grid's top.
    let touch: CGRect
    /// The button that is drawn in it.
    let shown: CGRect

    private static let edge: CGFloat = 2
    private static let clear: CGFloat = 2

    init(corner: CGSize) {
        touch = CGRect(x: 0, y: -PuzzleRoom.gap, width: corner.width, height: corner.height + PuzzleRoom.gap)
        shown = CGRect(x: Self.edge, y: 0, width: max(0, corner.width - Self.edge - Self.clear), height: max(0, corner.height - Self.clear))
    }
}

/// Shows or hides the names beside one section's squares, where icons always show. Filled while they show.
struct NamesButton: View {
    let place: NamesButtonPlace
    @Binding var areShown: Bool
    @Environment(\.areControlsOff) private var isOff

    var body: some View {
        let shown = place.shown, touch = place.touch
        Button { areShown.toggle() } label: {
            ControlLabel(title: "Names", symbol: nil, isLarge: false)
                .foregroundStyle(areShown ? PageColor.shownText : PageColor.link)
                .controlBackground(areShown ? PageColor.shown : PageColor.card, isLarge: false)
                // An outline, so that being on doesn't depend on a shade of color.
                .overlay { if areShown { RoundedRectangle(cornerRadius: Corner.namesButton).strokeBorder(isOff ? PageColor.off : PageColor.shownText, lineWidth: 2) } }
                .padding(EdgeInsets(top: shown.minY - touch.minY, leading: shown.minX, bottom: touch.maxY - shown.maxY, trailing: touch.maxX - shown.maxX))
                .contentShape(Rectangle())
        }
        .buttonStyle(ControlButtonStyle())
        .disabled(isOff)
        .environment(\.smallWords, SmallWords(words: ["Names"], width: shown.width))
        .accessibilityLabel("Names")
        .accessibilityValue(areShown ? "On" : "Off")
        .accessibilityAddTraits(.isToggle)
        .accessibilityHint("Shows or hides the names beside the icons")
        .frame(width: touch.width, height: touch.height)
        .offset(x: touch.minX, y: touch.minY)
    }
}
