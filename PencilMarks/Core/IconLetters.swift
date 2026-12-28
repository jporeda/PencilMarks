// What tells names apart whose icons look the same.

import Foundation

/// Two letters for each name that shares its symbol or letter with another
/// name of its category, such as three rooms that all got a door.
enum IconLetters {
    /// Names with an icon of their own, or with a drawing from a page, have no letters here.
    static func pairs(for definition: GridDefinition, icons: [ItemRef: ItemIcon]) -> [ItemRef: String] {
        var pairs: [ItemRef: String] = [:]
        for (index, category) in definition.categories.enumerated() {
            let refs = category.items.indices.map { ItemRef(category: index, item: $0) }
            let looks = Dictionary(grouping: refs) { look(of: icons[$0], name: category.items[$0.item]) }
            var taken: Set<String> = []
            for ref in refs {
                guard let look = look(of: icons[ref], name: category.items[ref.item]), looks[look, default: []].count > 1 else { continue }
                let choices = choices(for: category.items[ref.item])
                guard let pair = choices.first(where: { !taken.contains($0) }) ?? choices.first else { continue }
                taken.insert(pair)
                pairs[ref] = pair
            }
        }
        return pairs
    }

    /// What is drawn, without its color; nil for a drawing or for no icon.
    private static func look(of icon: ItemIcon?, name: String) -> String? {
        guard let icon, icon.picture == nil else { return nil }
        return icon.isLetter ? ItemIcon.letter(in: name).map { "letter " + $0 } : icon.symbol
    }

    /// The first letters of two words, then the first letter with each later one.
    private static func choices(for name: String) -> [String] {
        let words = name.split { !$0.isLetter && !$0.isNumber }
        guard let first = words.first?.first?.uppercased() else { return [] }
        let initials = words.dropFirst().compactMap(\.first).map { first + $0.uppercased() }
        return initials + (words.first?.dropFirst() ?? "").map { first + $0.lowercased() } + [first]
    }
}
