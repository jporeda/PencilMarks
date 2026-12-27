// The icon of one name in a series: a symbol, or the name's own letter, and
// a color, with the rule that picks one from the name. Pure data; the
// screens turn it into a picture.

import Foundation

/// The colors an icon can have.
enum ItemIconColor: String, Codable, CaseIterable, Sendable {
    case red, orange, yellow, green, teal, blue, indigo, purple, pink, brown, gray

    /// The colors a letter icon starts with, before the dull last two.
    static let bright = allCases.filter { $0 != .brown && $0 != .gray }
}

/// A symbol (an SF Symbols name) and its color. A letter icon is saved with
/// `letterSymbol` as its symbol; which letter it shows is always read from
/// the name beside it, so it follows a corrected name.
struct ItemIcon: Codable, Hashable, Sendable {
    static let letterSymbol = "letter"

    var symbol: String
    var color: ItemIconColor

    init(symbol: String, color: ItemIconColor) {
        self.symbol = symbol
        self.color = color
    }

    /// Reads a saved icon. A missing symbol or a color this app doesn't know
    /// gives a letter or gray, so one odd icon never makes a series unreadable.
    init(from decoder: Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        symbol = (try? values.decode(String.self, forKey: .symbol)) ?? Self.letterSymbol
        color = (try? values.decode(ItemIconColor.self, forKey: .color)) ?? .gray
    }

    /// Whether it is drawn as a letter: saved as one, or with a symbol that is not on offer.
    var isLetter: Bool { ItemIconBank.name(of: symbol) == nil }

    /// The icon a name starts with. A word the bank knows ("Red Car") gets
    /// one of its symbols; any other name gets its letter. A color in the
    /// name is used; otherwise the color looks random. The same name always
    /// gives the same icon, ignoring case and surrounding spaces.
    static func suggested(for name: String) -> ItemIcon {
        var random = SeededRandom(seed: seed(for: name.nameKey))
        let matches = ItemIconBank.matches(for: name)
        let symbol = matches.isEmpty ? letterSymbol : matches[random.below(matches.count)].symbol
        let colors = matches.isEmpty ? ItemIconColor.bright : ItemIconColor.allCases
        let color = colorNamed(in: name) ?? colors[random.below(colors.count)]
        return ItemIcon(symbol: symbol, color: color)
    }

    /// The letter a name is drawn as: its first capital, or its first letter
    /// if it has none ("van Dijk" is D, "Ünal" is Ü). A name without letters
    /// gives its first character, and an empty one nothing.
    static func letter(in name: String) -> String? {
        if let capital = name.first(where: { $0.isUppercase }) { return String(capital) }
        guard let first = name.first(where: \.isLetter) ?? name.trimmed.first else { return nil }
        let capital = first.uppercased()
        return capital.count == 1 ? capital : String(first)
    }

    /// The first color a name mentions.
    static func colorNamed(in name: String) -> ItemIconColor? {
        words(in: name).lazy.compactMap(ItemIconColor.init(rawValue:)).first
    }

    /// A name's words in lowercase.
    static func words(in name: String) -> [String] {
        name.nameKey.split { !$0.isLetter && !$0.isNumber }.map(String.init)
    }

    /// FNV-1a. Swift's own hash differs between launches.
    private static func seed(for text: String) -> UInt64 {
        text.utf8.reduce(0xCBF2_9CE4_8422_2325) { ($0 ^ UInt64($1)) &* 0x0000_0100_0000_01B3 }
    }
}

/// Which colors the letter icons of a list use, so that names with the same
/// letter start with different colors for as long as there are any left.
struct LetterColors {
    private var taken: [String: Set<ItemIconColor>] = [:]

    /// The icon a new name starts with. A color in the name is always used.
    func icon(for name: String) -> ItemIcon {
        var icon = ItemIcon.suggested(for: name)
        guard icon.isLetter, ItemIcon.colorNamed(in: name) == nil,
              let letter = ItemIcon.letter(in: name), let used = taken[letter] else { return icon }
        let bright = ItemIconColor.bright
        let start = bright.firstIndex(of: icon.color) ?? 0
        let inTurn = bright[start...] + bright[..<start] + [.brown, .gray]
        icon.color = inTurn.first { !used.contains($0) } ?? icon.color
        return icon
    }

    /// Counts a name's color as used.
    mutating func note(_ name: String, _ icon: ItemIcon) {
        guard icon.isLetter, let letter = ItemIcon.letter(in: name) else { return }
        taken[letter, default: []].insert(icon.color)
    }
}
