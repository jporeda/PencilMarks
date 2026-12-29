// The app's own colors. In a folder that uses no other, so every screen can.

import SwiftUI
import UIKit

/// The colors of every page, each with a light and a dark form.
enum PageColor {
    /// Behind everything on a page.
    static let page = Color(.systemGroupedBackground)
    /// Cards, rows and white buttons.
    static let card = Color(.secondarySystemGroupedBackground)
    /// The only grey used for words. At least 7:1 on every background here.
    static let quietText = adaptive(light: 0x48484A, dark: 0xC7C7CC)
    /// Words that say what is wrong. At least 7:1 on the page and on cards.
    static let problem = adaptive(light: 0x9A0F0A, dark: 0xFFA39E)
    /// Words and symbols that can be tapped.
    static let link = adaptive(light: 0x0062CC, dark: 0x6CB4FF)
    /// Behind the white words of the main button.
    static let solid = adaptive(light: 0x0066DB, dark: 0x0A6AD6)
    /// Behind the blue words of a second button.
    static let soft = adaptive(light: 0xE5EDFA, dark: 0x25344A)
    /// Behind the button of the part that shows, and its words.
    static let shown = adaptive(light: 0xCFE0F8, dark: 0x2F4A70)
    static let shownText = adaptive(light: 0x004A9C, dark: 0xFFFFFF)
    /// The clue being read.
    static let reading = adaptive(light: 0xFEF1C6, dark: 0x4A3C10)
    /// The edge of the clue being read, and the half circle of a partly done one.
    static let readingEdge = adaptive(light: 0xC05A00, dark: 0xFFB04D)

    /// A section where names of the clue being read cross.
    static let crossing = adaptive(light: 0xB3126B, dark: 0xFF7ABF)

    /// What Undo is about to change, and behind the words of its button. At least 3:1 on every square, mistakes too.
    static let undo = adaptive(light: 0xC8102E, dark: 0xFF5A52)
    /// The words on it, at least 4.5:1.
    static let undoText = adaptive(light: 0xFFFFFF, dark: 0x000000)

    /// Words and symbols of a control that is off for a moment, at least 5:1 on the two greys behind them.
    static let off = adaptive(light: 0x57575C, dark: 0xB4B4BA)
    /// Behind such a control, and behind one that is on.
    static let offBack = adaptive(light: 0xE6E6EB, dark: 0x2C2C2E)
    static let offShown = adaptive(light: 0xD6D6DC, dark: 0x3A3A3C)

    private static func adaptive(light: Int, dark: Int) -> Color {
        Color(UIColor { traits in
            let value = traits.userInterfaceStyle == .dark ? dark : light
            return UIColor(red: CGFloat(value >> 16 & 0xFF) / 255,
                           green: CGFloat(value >> 8 & 0xFF) / 255,
                           blue: CGFloat(value & 0xFF) / 255, alpha: 1)
        })
    }
}
