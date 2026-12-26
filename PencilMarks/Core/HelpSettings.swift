// The kinds of help a person can switch on for a logic grid. All start off:
// by default the app is a plain scratch pad.

import Foundation

/// Which kinds of help are switched on for one puzzle. Every kind starts off.
struct HelpSettings: Codable, Hashable, Sendable {
    /// Placing a dot crosses out the rest of its row and column in that block.
    var fillCrosses = false
    /// Squares that contradict each other are marked as mistakes.
    var flagMistakes = false
    /// Matches carry across categories: if A goes with B, then whatever is
    /// known about A and a third item is also marked for B, and the reverse.
    var carryMatches = false

    /// No help at all.
    static let none = HelpSettings()
}
