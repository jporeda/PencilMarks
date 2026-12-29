// The colors of the grid and of the small maps of it. In a folder that uses no other, so every screen can.

import SwiftUI
import UIKit

/// The colors of the grid. The rest of the screen uses the same blue and yellow, from `PageColor`.
/// The lines around sections and the marks are in the color of words, black or white.
enum BoardColor {
    // MARK: Squares

    /// Behind the squares.
    static let paper = PageColor.card
    /// Between squares: strong enough to follow a row in light and dark mode.
    static let line = Color(UIColor { traits in
        traits.userInterfaceStyle == .dark ? UIColor(white: 1, alpha: 0.4) : UIColor(white: 0, alpha: 0.3)
    })
    /// Around the square last marked, and the letters of a name while it is pressed.
    static let blue = PageColor.link
    /// Rows and columns of the names in the clue being read.
    static let mentioned = PageColor.reading
    /// On the squares that lifting the finger would mark.
    static let pressedSquares = PageColor.link.opacity(0.25)
    /// The corner and the thin line of a square that is a mistake.
    static let wrong = Color.red
    /// How strong the red over the whole of such a square is, and that red.
    static let wrongShare = 0.18
    static let wrongWash = Color.red.opacity(wrongShare)

    // MARK: Names and sections

    /// Behind a name or a category's title while it is pressed.
    static let pressedName = PageColor.link.opacity(0.25)
    /// On every section while Zoom waits for one.
    static let section = PageColor.link.opacity(0.16)
    /// On the section under the finger then.
    static let pressedSection = PageColor.link.opacity(0.75)
    /// Added to all of them, on and off, when a tap hits none.
    static let blinkingSection = PageColor.link.opacity(0.5)

    // MARK: Small maps

    /// Around a section that is nothing special.
    static let mapLine = PageColor.quietText.opacity(0.6)
    /// On a section where names of the clue being read cross.
    static let mapCrossing = PageColor.crossing.opacity(0.35)
    /// Between the arms of the arrows' cross.
    static let betweenArrows = PageColor.card.opacity(0.55)
}
