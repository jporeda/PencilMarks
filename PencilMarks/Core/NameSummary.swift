// Names read aloud for a list: all of a short one, the first few of
// a long one. Pure text rules, no UI.

import Foundation

/// The names to say from a list, and how many are left out.
struct NameSummary: Equatable, Sendable {
    let names: [String]
    let moreCount: Int

    /// Up to 12 names are all said; of more, the first 10.
    init(_ all: [String]) {
        names = all.count > 12 ? Array(all.prefix(10)) : all
        moreCount = all.count - names.count
    }

    /// "and 14 more", or nil when every name is said.
    var moreText: String? { moreCount > 0 ? "and \(moreCount) more" : nil }

    /// The names with commas, for reading aloud.
    var spoken: String {
        ([names.joined(separator: ", ")] + [moreText].compactMap(\.self)).joined(separator: " ")
    }
}
