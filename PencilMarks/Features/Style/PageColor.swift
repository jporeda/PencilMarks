// The app's own colors. In a folder that uses no other, so every screen can.

import SwiftUI
import UIKit

/// The colors of every page. Screens name what they mean and write no color themselves, which `.swift-layers` checks.
/// Those of the grid are in `BoardColor`. Two that are equal today are still two where they mean different things.
enum PageColor {
    /// Behind everything on a page.
    static let page = Color(.systemGroupedBackground)
    /// Cards, rows and white buttons.
    static let card = Color(.secondarySystemGroupedBackground)
    /// The only grey used for words. At least 7:1 on every background here.
    static let quietText = adaptive(light: 0x48484A, dark: 0xC7C7CC)
    /// The only red used for words: what is wrong, and what deletes, with the signs beside them. At least 7:1 on pages and cards, and
    /// 4.5:1 on fields and bars.
    static let problem = adaptive(light: 0x9A0F0A, dark: 0xFFB0AB)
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

    // MARK: Words and signs on a color

    /// Words on the main button and on anything else that is filled with `solid`.
    static let solidText = Color.white
    /// Behind Cancel on the Zoom button, which is filled with `solid` then.
    static let cancelOnSolid = Color.white

    // MARK: Done, wrong, deleting

    /// The check mark of what is finished or saved. Words beside it say the same.
    static let check = Color.green
    /// "Ready" beside a category that a puzzle can use.
    static let ready = Color.green.mix(with: .primary, by: 0.35)
    /// The bars over a new series' categories: one that is done, and one still to do.
    static let stepDone = Color.green
    static let stepToDo = Color(.systemFill)
    /// The large check mark of a solved puzzle, and what is behind it.
    static let solvedCheck = Color.white
    static let solved = Color(red: 0.13, green: 0.48, blue: 0.23)
    /// "New" beside an item in the guided import, and behind it.
    static let newBadgeText = adaptive(light: 0x0A6B2E, dark: 0x8CE6A6)
    static let newBadge = adaptive(light: 0xDEF2E3, dark: 0x1D4A30)
    /// Behind the white symbol of Delete, where a row slides to the side. Words that delete are in `problem`.
    static let deleteSwipe = Color.red

    // MARK: Fields and small grey buttons

    /// Behind a field to type in, in a box or a page.
    static let field = Color(.tertiarySystemFill)
    /// Behind the search field of the home page and of Search.
    static let searchField = Color(.systemGray5)
    /// Behind the words read from a page, to correct before they are used.
    static let readText = Color(.secondarySystemBackground)
    /// Behind a small button at the end of a row, and the one that chooses where a new puzzle goes.
    static let smallButton = Color(.tertiarySystemFill)
    /// Behind Bring Back and Undo in the Archive.
    static let archiveButton = Color(.systemGray5)
    /// Behind a box's second button, and its main one while that is off.
    static let boxButton = Color(.secondarySystemFill)
    /// Behind a page's button that is grey while it is off.
    static let buttonOff = Color(.secondarySystemFill)
    /// The line around a tag that isn't chosen.
    static let tagEdge = Color(.separator)
    /// The arrow at the end of a row that opens something.
    static let rowArrow = Color(.tertiaryLabel)
    /// The check mark on the color chosen for an icon: white, or black where white would be less than 3:1 on it.
    static func iconColorCheck(on color: Color) -> Color {
        Color(UIColor { traits in
            contrast(.white, UIColor(color), in: traits) >= 3 ? .white : .black
        })
    }
    /// The short line where the table of matches has no name yet.
    static let noMatch = quietText.opacity(0.5)

    /// Behind the headings of the table of matches, and behind the names that lead its rows. `quietText` is at least 7:1 on it.
    static let tableHead = adaptive(light: 0xEDEDF2, dark: 0x2C2C2E)
    /// The lines between the rows and columns of that table, and around it.
    static let tableLine = Color(.separator)

    // MARK: Boxes and bars over a page

    /// Behind what is in a box over a page.
    static let box = Color(.secondarySystemGroupedBackground)
    /// Over the page behind every box, so that the box stands out.
    static let boxDimming = Color.black.opacity(0.4)
    /// The bar with Undo, dark in light mode too: behind it, its words, its button and its shadow.
    static let undoBar = adaptive(light: 0x2B2B2E, dark: 0x3A3A3C)
    /// The line around it, at least 3:1 on dark pages, on cards and beside the bar. In light mode it is as dark as the bar.
    static let undoBarEdge = adaptive(light: 0x2B2B2E, dark: 0x8E8E93)
    static let undoBarText = Color.white
    static let undoBarLink = Color(red: 0.55, green: 0.78, blue: 1)
    static let undoBarShadow = Color.black.opacity(0.25)
    /// Around the message over the clue, and its shadow.
    static let statusEdge = link.opacity(0.35)
    static let statusShadow = Color.black.opacity(0.15)
    /// The strip at the side of the clue's card, with the largest text.
    static let clueCardEdge = Color.yellow

    // MARK: The camera

    /// Around what the camera sees and a photo to crop, in light mode too, with the words and the shutter on it.
    static let camera = Color.black
    static let cameraText = Color.white
    /// Over the part of a photo that is cut off.
    static let cropDimming = Color.black.opacity(0.55)
    /// The line around the page in a photo, and its corners.
    static let cropLine = Color.yellow
    /// Inside a corner's circle, so that the photo shows through.
    static let cropHandle = Color.black.opacity(0.25)

    // MARK: What a search found

    /// Behind the letters that were found, the same yellow in dark mode, so the letters on it are always black.
    static let found = Color(red: 1, green: 0.88, blue: 0.48)
    static let foundText = Color.black

    /// How far apart two colors are, from 1 to 21, as the web's accessibility rules (WCAG) measure it.
    static func contrast(_ one: UIColor, _ other: UIColor, in traits: UITraitCollection) -> CGFloat {
        func light(_ color: UIColor) -> CGFloat {
            var red: CGFloat = 0, green: CGFloat = 0, blue: CGFloat = 0, alpha: CGFloat = 0
            color.resolvedColor(with: traits).getRed(&red, green: &green, blue: &blue, alpha: &alpha)
            let parts = [red, green, blue].map { $0 <= 0.04045 ? $0 / 12.92 : pow(($0 + 0.055) / 1.055, 2.4) }
            return parts[0] * 0.2126 + parts[1] * 0.7152 + parts[2] * 0.0722
        }
        let both = [light(one), light(other)].sorted()
        return (both[1] + 0.05) / (both[0] + 0.05)
    }

    private static func adaptive(light: Int, dark: Int) -> Color {
        Color(UIColor { traits in
            let value = traits.userInterfaceStyle == .dark ? dark : light
            return UIColor(red: CGFloat(value >> 16 & 0xFF) / 255,
                           green: CGFloat(value >> 8 & 0xFF) / 255,
                           blue: CGFloat(value & 0xFF) / 255, alpha: 1)
        })
    }
}
