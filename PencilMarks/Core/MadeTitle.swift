// Numbers a made puzzle's title so two puzzles in the library don't look
// the same. Pure data, no storage or UI.

import Foundation

/// The title rule for made puzzles.
enum MadeTitle {
    /// `wanted`, or `wanted` with the first number from 2 up that no
    /// existing title uses. Titles are compared ignoring case and
    /// surrounding spaces.
    static func unique(_ wanted: String, among existing: [String]) -> String {
        let taken = Set(existing.map(\.nameKey))
        var title = wanted
        var number = 2
        while taken.contains(title.nameKey) {
            title = "\(wanted) \(number)"
            number += 1
        }
        return title
    }

    /// `name` with the first number from 1 up that no existing title uses:
    /// "Manor 1", then "Manor 2".
    static func numbered(_ name: String, among existing: [String]) -> String {
        let taken = Set(existing.map(\.nameKey))
        var number = 1
        while taken.contains("\(name) \(number)".nameKey) { number += 1 }
        return "\(name) \(number)"
    }
}
