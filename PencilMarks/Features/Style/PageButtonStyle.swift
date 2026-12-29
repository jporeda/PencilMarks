// The app's wide and small rounded buttons.

import SwiftUI

/// A rounded button with its words in full: solid blue, pale blue or white.
struct PageButtonStyle: ButtonStyle {
    enum Kind {
        /// The one main button.
        case solid
        /// A second choice beside or under it, on a card.
        case soft
        /// A button on the grey page.
        case card
    }

    var kind: Kind
    /// Takes the whole width; otherwise as wide as its words.
    var isWide = true
    /// Draws the button grey while it is off. The pages of a puzzle dim theirs with `changesPuzzle` instead.
    var greysWhenOff = false
    /// The room beside the words, less where two long ones share a row.
    var sideRoom: CGFloat = 16
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .fontWeight(.semibold)
            .multilineTextAlignment(.center)
            .fixedSize(horizontal: false, vertical: true)
            .foregroundStyle(isGrey ? Color.secondary : kind == .solid ? PageColor.solidText : PageColor.link)
            .padding(.horizontal, sideRoom)
            .padding(.vertical, 8)
            .frame(maxWidth: isWide ? .infinity : nil, minHeight: isWide ? 48 : 44)
            .background(background, in: RoundedRectangle(cornerRadius: Corner.pageButton))
            .contentShape(RoundedRectangle(cornerRadius: Corner.pageButton))
            .opacity(configuration.isPressed ? 0.6 : 1)
    }

    private var isGrey: Bool { greysWhenOff && !isEnabled }

    private var background: Color {
        if isGrey { return PageColor.buttonOff }
        return switch kind {
        case .solid: PageColor.solid
        case .soft: PageColor.soft
        case .card: PageColor.card
        }
    }
}
