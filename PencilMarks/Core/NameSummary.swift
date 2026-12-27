// The names shown under a category: all of a short list, the first few of
// a long one. Pure text rules, no UI.

import Foundation

/// The names to show from a list, and how many are left out.
struct NameSummary: Equatable, Sendable {
    let names: [String]
    let moreCount: Int

    /// Up to 12 names are all shown; of more, the first 10. In large text,
    /// where each name has a line of its own, the first 5.
    init(_ all: [String], inLargeText: Bool) {
        let (limit, shown) = inLargeText ? (5, 5) : (12, 10)
        names = all.count > limit ? Array(all.prefix(shown)) : all
        moreCount = all.count - names.count
    }

    /// "and 14 more", or nil when every name is shown.
    var moreText: String? { moreCount > 0 ? "and \(moreCount) more" : nil }

    /// The names with commas, for reading aloud.
    var spoken: String {
        ([names.joined(separator: ", ")] + [moreText].compactMap(\.self)).joined(separator: " ")
    }

    /// The names with commas, to be shown wrapping between names and never inside one.
    var line: String {
        let unbroken = names.map {
            $0.replacingOccurrences(of: " ", with: "\u{00A0}").replacingOccurrences(of: "-", with: "-\u{2060}")
        }
        return ([unbroken.joined(separator: ", ")] + [moreText].compactMap(\.self)).joined(separator: " ")
    }
}
