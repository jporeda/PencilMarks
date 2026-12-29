// How round the corners of everything are, in one file.

import CoreGraphics

/// How round corners are, in points, by what has them. A shape that is as round as it can be is a capsule or a circle,
/// and a small one whose size changes has a share of its size: neither is here.
enum Corner {
    // MARK: Cards on pages

    /// A white card on a page.
    static let pageCard: CGFloat = 16
    /// A clue or its note on its own page, and the clue a hint is about.
    static let textCard: CGFloat = 12
    /// The table of matches.
    static let matchesTable: CGFloat = 12
    /// The card to move, archive or delete a puzzle.
    static let organizeCard: CGFloat = 24
    /// The guided import: a white card with rows.
    static let guidedCard: CGFloat = 22
    /// The guided import: the card with a category's name, and the one with the steps.
    static let guidedLargeCard: CGFloat = 25

    // MARK: Boxes over a page

    /// The box for the name of a folder or a tag.
    static let nameBox: CGFloat = 30
    /// The box for an item, a category or a value.
    static let seriesBox: CGFloat = 28
    /// The guided import's box to correct something.
    static let guidedBox: CGFloat = 22
    /// The box that asks to wait.
    static let waitBox: CGFloat = 20
    /// The dark bar with Undo.
    static let undoBar: CGFloat = 18
    /// The message over the bar with Move, Tags, Archive and Delete.
    static let barMessage: CGFloat = 16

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
    /// Behind an item's icon.
    static let icon: CGFloat = 10
    /// The same in a puzzle's list of a category, at the usual text size.
    static let categoryIcon: CGFloat = 9
    /// The line around the icon that is chosen.
    static let iconChoice: CGFloat = 12

    // MARK: A puzzle's screen

    /// The clue box.
    static let clueBox: CGFloat = 16
    /// The message over the clue.
    static let statusCard: CGFloat = 16
    /// The panel with the angles of the names.
    static let anglesPanel: CGFloat = 16
    /// A button in the clue box.
    static let clueButton: CGFloat = 12
    /// The bar with the section's name.
    static let sectionBar: CGFloat = 12
    /// The two parts of that bar with the largest text.
    static let largeSectionBar: CGFloat = 16
    /// The card of the largest text sizes, with the clue and its buttons, and those buttons.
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
