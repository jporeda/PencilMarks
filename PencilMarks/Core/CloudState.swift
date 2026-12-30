// What the home screen's Options says about iCloud.

import Foundation

/// Whether the saved puzzles are kept in iCloud, for the home screen's Options.
enum CloudState: Hashable, Sendable {
    case on
    case notSignedIn
    /// This build of the app has no iCloud container, or the store is one that never uses it.
    case noContainer
    /// The store couldn't be opened with iCloud, or iCloud can't say whether it can be used.
    case unavailable

    var line: String {
        switch self {
        case .on: "iCloud: on"
        case .notSignedIn: "On this iPhone only: not signed in to iCloud"
        case .noContainer: "On this iPhone only"
        case .unavailable: "On this iPhone only: iCloud couldn't be used"
        }
    }
}
