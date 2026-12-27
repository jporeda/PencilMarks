// Finds a puzzle's names in the words of a clue.

import Foundation

/// Looks for item names in text. Case and accents don't matter, a name
/// must be whole words, and the longest name wins, so "Rose Garden" is not
/// also "Rose". It only finds names; it doesn't understand the clue.
enum NameFinder {
    /// One name, letter by letter, and the items that have it.
    private struct Name {
        var letters: [String]
        var items: [ItemRef]
    }

    /// The items named in the text, each once, in the order they appear. A
    /// name two categories share counts for both, unless the text says
    /// which: "Rose (Flowers)".
    static func items(in text: String, of definition: GridDefinition) -> [ItemRef] {
        let letters = fold(text)
        let known = names(of: definition)
        var found: [ItemRef] = []
        var index = 0
        while index < letters.count {
            guard let name = known.first(where: { matches($0.letters, at: index, in: letters) }) else {
                index += 1
                continue
            }
            let end = index + name.letters.count
            for item in meant(name.items, before: letters[end...], definition) where !found.contains(item) {
                found.append(item)
            }
            index = end
        }
        return found
    }

    /// Every different name, longest first.
    private static func names(of definition: GridDefinition) -> [Name] {
        var result: [Name] = []
        for (category, list) in definition.categories.enumerated() {
            for (item, name) in list.items.enumerated() {
                let letters = fold(name.trimmed)
                guard !letters.isEmpty else { continue }
                let ref = ItemRef(category: category, item: item)
                if let index = result.firstIndex(where: { $0.letters == letters }) {
                    result[index].items.append(ref)
                } else {
                    result.append(Name(letters: letters, items: [ref]))
                }
            }
        }
        // Two different names of one length can't both match in one place,
        // so their order makes no difference.
        return result.sorted { $0.letters.count > $1.letters.count }
    }

    /// The items meant when "(Category)" follows a shared name, or all of them.
    private static func meant(_ items: [ItemRef], before rest: ArraySlice<String>,
                              _ definition: GridDefinition) -> [ItemRef] {
        guard items.count > 1 else { return items }
        let named = items.filter { rest.starts(with: fold(" (\(definition.categories[$0.category].name))")) }
        return named.isEmpty ? items : named
    }

    private static func matches(_ name: [String], at start: Int, in letters: [String]) -> Bool {
        let end = start + name.count
        return end <= letters.count && letters[start..<end].elementsEqual(name)
            && !isJoined(start, in: letters) && !isJoined(end, in: letters)
    }

    /// Whether the letters on both sides of a place belong to one word or
    /// one number, such as "3:00" or "1.5".
    private static func isJoined(_ place: Int, in letters: [String]) -> Bool {
        guard place > 0, place < letters.count else { return false }
        let before = letters[place - 1], after = letters[place]
        if isWordPart(before) && isWordPart(after) { return true }
        if isPoint(after), place + 1 < letters.count { return isDigit(before) && isDigit(letters[place + 1]) }
        if isPoint(before), place > 1 { return isDigit(letters[place - 2]) && isDigit(after) }
        return false
    }

    private static func isPoint(_ letter: String) -> Bool { [":", ".", ","].contains(letter) }

    private static func isDigit(_ letter: String) -> Bool { letter.first?.isNumber ?? false }

    private static func isWordPart(_ letter: String) -> Bool {
        letter.first.map { $0.isLetter || $0.isNumber } ?? false
    }

    /// The text one character at a time, without case or accents and with
    /// curly apostrophes made straight.
    private static func fold(_ text: String) -> [String] {
        text.map { letter in
            letter == "\u{2019}" ? "'" : String(letter)
                .folding(options: [.caseInsensitive, .diacriticInsensitive, .widthInsensitive], locale: nil)
        }
    }
}
