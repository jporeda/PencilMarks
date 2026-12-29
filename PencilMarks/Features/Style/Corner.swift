// How round the corners of everything are, in one file.

import CoreGraphics

/// How round corners are, in points, by what has them. A shape that is as round as it can be is a capsule or a circle,
/// and a small one whose size changes has a share of its size: neither is here.
enum Corner {
    // MARK: Boxes and cards

    /// Every box over a page, that dims what is behind it. Rounder than a card.
    static let box: CGFloat = 28
    /// Every card, on a page, in a box or in a puzzle, and the bars and messages that lie over a page.
    static let card: CGFloat = 16

    // MARK: Fields

    /// A field to type in, inside a box or a page.
    static let field: CGFloat = 10
    /// The field of the box for a folder's or a tag's name.
    static let nameBoxField: CGFloat = 14
    /// A field of the guided import's box.
    static let guidedField: CGFloat = 12
    /// The search field of the home page and of Search.
    static let searchField: CGFloat = 12
    /// The words read from a page, to correct before they are used.
    static let readText: CGFloat = 10

    // MARK: Buttons and small things on pages

    /// A button of a page, as wide as the page or as its words.
    static let pageButton: CGFloat = 24
    /// New Folder and the others over a series' puzzles.
    static let seriesTool: CGFloat = 22
    /// The button that chooses where a new puzzle goes.
    static let placeButton: CGFloat = 22
    /// True, False and the other choices under a statement.
    static let statementButton: CGFloat = 12
    /// A tag.
    static let tag: CGFloat = 20
    /// "New" beside an item in the guided import.
    static let badge: CGFloat = 9
    /// A small photo of a page, in a row of them.
    static let smallPhoto: CGFloat = 4
    /// Behind an item's icon.
    static let icon: CGFloat = 10
    /// The same in a puzzle's list of a category, at the usual text size.
    static let categoryIcon: CGFloat = 9
    /// The line around the icon that is chosen.
    static let iconChoice: CGFloat = 12

    // MARK: A puzzle's screen

    /// A button in the clue box.
    static let clueButton: CGFloat = 12
    /// The bar with the section's name.
    static let sectionBar: CGFloat = 12
    /// The two parts of that bar with the largest text.
    static let largeSectionBar: CGFloat = 16
    /// The clue's card of the largest text sizes, rounder than others for the buttons in it, and those buttons.
    static let largeTextCard: CGFloat = 20
    static let largeTextButton: CGFloat = 18
    /// The buttons under the grid: where they are as large as can be, usually, and where they are small.
    static let largeControl: CGFloat = 20
    static let control: CGFloat = 14
    static let smallControl: CGFloat = 10
    /// Behind the arrows.
    static let arrows: CGFloat = 12

    // MARK: The grid

    /// Zoom.
    static let zoomButton: CGFloat = 10
    /// The line around the Names button of one section while names show.
    static let namesButton: CGFloat = 10
    /// The line around Titles, Icons or Names of the largest text sizes, while it is on.
    static let largeLabelSwitch: CGFloat = 10
    /// The line around Titles, Icons or Names beside the whole grid, while it is on.
    static let labelSwitch: CGFloat = 9
    /// Behind a category's title on the grid, while it is lit or pressed.
    static let gridTitle: CGFloat = 6
    /// A section while Zoom waits for one, and the names on it.
    static let sectionTile: CGFloat = 11
    static let sectionNames: CGFloat = 9
    /// The red line around a square that Undo would change.
    static let undoneSquare: CGFloat = 3
    /// The small map in the empty corner of the whole grid.
    static let cornerMap: CGFloat = 12
}
