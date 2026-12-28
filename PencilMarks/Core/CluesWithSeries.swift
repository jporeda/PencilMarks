// Starts a puzzle from clues read from a page and the categories of a series.

import Foundation

extension SeriesPuzzleForm {
    /// A puzzle to check and save: the chosen categories, and in each the
    /// items picked and those the clues name. A category with just as many items as the
    /// puzzle takes has them all. Other places are left blank, not guessed.
    func draft(withClues clues: [String]) -> PuzzleDraft {
        let lists = series.lists.filter { chosen.contains($0.id) }
        let text = clues.joined(separator: "\n")
        let named = lists.map { list -> [String] in
            let picked = pickedItems(in: list)
            return picked + list.items.filter { !picked.contains($0) && Self.isNamed($0, in: text) }
        }
        let limits = GridDefinition.itemCountRange
        let count = min(max(itemCount, named.map(\.count).max() ?? 0), limits.upperBound)
        var draft = PuzzleDraft.blank(categoryCount: lists.count, itemCount: count)
        for (index, list) in lists.enumerated() {
            let items = list.items.count == count ? list.items : Array(named[index].prefix(count))
            draft.fill(category: index, from: list, choosing: Set(items))
        }
        draft.clueTexts = clues
        return draft
    }

    /// Whether a text has the name as whole words, with or without "the".
    private static func isNamed(_ name: String, in text: String) -> Bool {
        var name = name.trimmed
        if name.lowercased().hasPrefix("the ") { name = String(name.dropFirst(4)).trimmed }
        var rest = text[...]
        while !name.isEmpty, let found = rest.range(of: name, options: [.caseInsensitive, .diacriticInsensitive]) {
            func isLetter(_ character: Character?) -> Bool { character.map { $0.isLetter || $0.isNumber } ?? false }
            let before = found.lowerBound == text.startIndex ? nil : text[text.index(before: found.lowerBound)]
            let after = found.upperBound == text.endIndex ? nil : text[found.upperBound]
            if !isLetter(before), !isLetter(after) { return true }
            rest = text[found.upperBound...]
        }
        return false
    }
}
