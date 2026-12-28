// What tells names apart whose icons look the same.

import Foundation

/// Two letters for each name that shares its symbol or letter with another
/// name of its category, such as three rooms that all got a door, or whose
/// letter would leave out the number it starts with.
enum IconLetters {
    /// Names with an icon of their own, or with a drawing from a page, have no letters here.
    static func pairs(for definition: GridDefinition, icons: [ItemRef: ItemIcon]) -> [ItemRef: String] {
        var pairs: [ItemRef: String] = [:]
        for (index, category) in definition.categories.enumerated() {
            let refs = category.items.indices.map { ItemRef(category: index, item: $0) }
            let looks = Dictionary(grouping: refs) { look(of: icons[$0], name: category.items[$0.item]) }
            // "10 am" is 10 and "35 points" is 35, unless another name here has the same number.
            let numbers = category.items.map(number)
            var taken: Set<String> = []
            for ref in refs {
                guard let look = look(of: icons[ref], name: category.items[ref.item]) else { continue }
                // A letter alone would be the P of "9 pm", without its number.
                let hidesNumber = icons[ref]?.isLetter == true && numbers[ref.item] != nil
                guard looks[look, default: []].count > 1 || hidesNumber else { continue }
                let own = numbers[ref.item].flatMap { number in numbers.count { $0 == number } == 1 ? [number] : nil } ?? []
                let choices = own + choices(for: category.items[ref.item])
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

    /// The number a name starts with, when it is short enough to read on an icon.
    private static func number(of name: String) -> String? {
        let digits = name.drop { !$0.isLetter && !$0.isNumber }.prefix(while: \.isNumber)
        // "3:30" is not 3.
        let rest = name[digits.endIndex...]
        let goesOn = [":", ".", ","].contains(rest.first) && rest.dropFirst().first?.isNumber == true
        return (1...2).contains(digits.count) && !goesOn ? String(digits) : nil
    }

    /// The first letters of two words, then the first letter with each later one.
    private static func choices(for name: String) -> [String] {
        let words = name.split { !$0.isLetter && !$0.isNumber }
        guard let first = words.first?.first?.uppercased() else { return [] }
        let initials = words.dropFirst().compactMap(\.first).map { first + $0.uppercased() }
        return initials + (words.first?.dropFirst() ?? "").map { first + $0.lowercased() } + [first]
    }
}
