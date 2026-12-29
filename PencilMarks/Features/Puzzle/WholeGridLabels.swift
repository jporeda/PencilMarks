// What a grid shows beside its squares, and where that is remembered.

import Foundation

/// Titles, icons and names, each on or off by itself.
struct WholeGridLabels: OptionSet, Hashable {
    let rawValue: Int
    /// What this version doesn't know is left out.
    init(rawValue: Int) { self.rawValue = rawValue & 0b111 }

    static let titles = WholeGridLabels(rawValue: 1)
    static let icons = WholeGridLabels(rawValue: 2)
    static let names = WholeGridLabels(rawValue: 4)

    /// The three in the order they are offered.
    static let each: [WholeGridLabels] = [.titles, .icons, .names]
    /// All eight ways to have them on and off.
    static let combinations: [WholeGridLabels] = (0..<8).map { WholeGridLabels(rawValue: $0) }

    /// Whether items show beside the squares, and not only their categories.
    var hasItems: Bool { !isDisjoint(with: [.icons, .names]) }

    /// The word on the button of one of the three.
    var word: String {
        switch self {
        case .titles: "Titles"
        case .icons: "Icons"
        default: "Names"
        }
    }

    // MARK: Remembered for every puzzle

    static let key = "wholeGridShows"
    /// Where versions before this one keep one of three words, and still find it.
    static let earlierKey = "wholeGridLabels"
    /// The same for one section: whether it shows icons in place of names.
    static let sectionKey = "sectionShowsIcons"
    /// Where it is remembered whether one section shows its categories' names.
    static let titlesKey = "sectionShowsTitles"

    /// What shows until the person changes it: what an earlier version showed, or titles.
    static func atFirst(in defaults: UserDefaults = .standard) -> WholeGridLabels {
        switch defaults.string(forKey: earlierKey) {
        case "icons": [.titles, .icons]
        case "names": [.titles, .names]
        default: .titles
        }
    }
}
