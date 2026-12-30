// What the app does about saved data it didn't write itself: the version
// number of the stored format, and the words for a puzzle or series that
// can only be looked at.

import Foundation

/// The version of the stored format: a puzzle's encoded parts and a series'
/// lists. Raise `current` when a version of the app starts saving something
/// an earlier one would lose by saving the same puzzle or series again.
enum StoredFormat {
    /// The format this version of the app reads and writes.
    static let current = 1

    /// Whether data marked with this version was saved by a newer app. No
    /// mark is the first format, from before the mark was kept.
    static func isNewer(_ version: Int?) -> Bool { (version ?? 1) > current }

    /// Shown on a series that a newer version of the app has changed.
    static let seriesMessage = "This series was changed in a newer version of Pencil Marks. "
        + "You can look at it, but not change it here. Update the app to work on it."
    /// For a puzzle from a newer version that is asked to change series.
    static let puzzleMoveMessage = "This puzzle was changed in a newer version of Pencil Marks, "
        + "so its series can't be changed here. Update the app to work on it."
    /// For a puzzle from a newer version that this one can't even show.
    static let cannotOpenMessage = "This puzzle was changed in a newer version of Pencil Marks. Update the app to open it."
}

/// Why an open puzzle can be looked at but not changed.
enum PuzzleLock: Hashable, Sendable {
    /// A newer version of the app saved it.
    case newerVersion
    /// Another device changed it while it was open, in a way this version can't read.
    case unreadableChange

    /// The line that stays at the top of the puzzle.
    var message: String {
        switch self {
        case .newerVersion:
            "This puzzle was changed in a newer version of Pencil Marks. "
                + "You can look at it, but not change it here. Update the app to work on it."
        case .unreadableChange:
            "A change from another device can't be read on this iPhone. "
                + "Your marks here are kept and nothing is written over them. "
                + "This puzzle can't be changed here for now. Update the app on both devices, then open it again."
        }
    }
}
