// The names under which the app remembers choices and places on this device, all in one file.

import Foundation

/// The name of every setting in `UserDefaults`, and of what a window keeps when iOS closes the app.
///
/// People's choices are stored under these names. A name that changes by a letter loses what was chosen, so a test
/// holds each of them. A new setting gets a new name here, never one that was used before.
enum SavedSetting {
    // MARK: For the whole app

    /// Light, dark, or as the device is: a word of `Appearance`.
    static let appearance = "appearance"
    /// How many lines of a clue show before it scrolls: a number of `ClueLines`.
    static let clueLines = "clueLines"
    /// The id of the puzzle on screen, which opens again when iOS closed the app.
    static let openPuzzle = "openPuzzle"
    /// Whether the finished puzzles on the home page are unfolded.
    static let homeShowsFinished = "showsFinished.home"
    /// The id of the series that the last new puzzle was saved in.
    static let lastSeries = "lastSeriesID"
    /// Whether the tip on sliding along a row of squares has been shown.
    static let slideTipWasShown = "slideTipShown"
    /// How high the keyboard was last, for boxes that open before it does.
    static let keyboardHeight = "keyboardHeight"
    /// The suggested properties that a person took away, one on each line.
    static let removedSuggestions = "removedPropertySuggestions"
    /// The pen, color and place of the tools for markup, as the system keeps them.
    static let markupTools = "markupTools"

    // MARK: For every puzzle's grid

    /// What shows beside the whole grid: a number that stands for titles, icons and names.
    static let wholeGridShows = "wholeGridShows"
    /// Where earlier versions keep one word for the same. It is only read.
    static let earlierWholeGridShows = "wholeGridLabels"
    /// Whether one section shows its icons without names.
    static let sectionShowsIcons = "sectionShowsIcons"
    /// Whether one section shows its categories' names.
    static let sectionShowsTitles = "sectionShowsTitles"
    /// The angle of the names over the columns, in degrees. Nothing until a person chooses one.
    static let topNamesAngle = "nameAngleTop"
    /// The angle of the names beside the rows, in degrees. Nothing until a person chooses one.
    static let sideNamesAngle = "nameAngleSide"

    // MARK: For each series, by its id

    /// How the puzzles on its page are sorted: a word of `PuzzleSort`.
    static func puzzleSort(series id: UUID) -> String { "puzzleSort.\(id.uuidString)" }
    /// Whether its page shows folders.
    static func showsFolders(series id: UUID) -> String { "showsFolders.\(id.uuidString)" }
    /// The ids of the folders that are open on its page.
    static func openFolders(series id: UUID) -> String { "openFolders.\(id.uuidString)" }
    /// The ids of the folders whose finished puzzles are unfolded.
    static func openFinished(series id: UUID) -> String { "openFinished.\(id.uuidString)" }
    /// Whether the finished puzzles in no folder are unfolded.
    static func showsFinished(series id: UUID) -> String { "showsFinished.\(id.uuidString)" }
    /// The order of its tags. Nil is for the tags of all series.
    static func tagOrder(series id: UUID?) -> String { "tagOrder.\(id?.uuidString ?? "all")" }

    /// The id of the photo that was looked at last.
    static func lastPhoto(series id: UUID) -> String { "lastPhoto.\(id.uuidString)" }

    // MARK: For one window, until it is closed

    /// What the Search page holds: its words, tags and ticks, as `SearchMemory`.
    static let search = "search"
    /// A half-typed name in the box for a folder or tag, after a line that says what it is for.
    static let nameBoxDraft = "nameBoxDraft"
    /// Whether puzzles are being selected on a series' page.
    static func isSelecting(series id: UUID) -> String { "isSelecting.\(id.uuidString)" }
    /// The ids of the puzzles that are ticked there.
    static func ticked(series id: UUID) -> String { "ticked.\(id.uuidString)" }

    // MARK: For tests

    /// What a walk-through test clears first, so that it starts as a new person would.
    static let clearedForWalkthroughs = [
        wholeGridShows, earlierWholeGridShows, sectionShowsIcons, sectionShowsTitles, topNamesAngle, sideNamesAngle,
        clueLines, appearance, removedSuggestions, openPuzzle,
    ]
}
