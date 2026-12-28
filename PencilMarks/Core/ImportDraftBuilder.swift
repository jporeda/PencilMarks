// Turns the text a person has checked into a puzzle draft: a title when the
// page has an obvious heading, and the clues. Categories are left blank.

import Foundation

/// Builds a `PuzzleDraft` from imported text. The grid is never guessed.
/// `split` says how the clues are told apart; nil uses the rule the text seems to follow.
enum ImportDraftBuilder {
    static func draft(from text: String, split: ClueSplit? = nil) -> PuzzleDraft {
        var lines = text.components(separatedBy: .newlines)
            .map(\.trimmed)
            .filter { !isCluesHeading($0) }
        while lines.first?.isEmpty == true { lines.removeFirst() }
        var draft = PuzzleDraft.blank()
        if let first = lines.first, isTitle(first, followedBy: lines.dropFirst()) {
            draft.title = first
            lines.removeFirst()
        }
        let rest = lines.joined(separator: "\n")
        draft.clueTexts = (split ?? .found(in: rest)).clues(in: rest)
        return draft
    }

    /// A line such as "Clues:" that only labels the list.
    private static func isCluesHeading(_ line: String) -> Bool {
        line.wholeMatch(of: /(?i)(the )?clues ?:?/) != nil
    }

    /// A heading is obvious only when numbered or bulleted clues, or four lines or more, follow and the first line
    /// is short, unnumbered, has no closing punctuation and is written in
    /// capitals or title case.
    private static func isTitle(_ line: String, followedBy rest: ArraySlice<String>) -> Bool {
        guard rest.count > 3 || [.numbers, .bullets].contains(ClueSplit.found(in: rest.joined(separator: "\n"))),
              !ImportTextCleaner.startsWithNumber(line),
              (3...40).contains(line.count),
              let last = line.last, !".,:;-".contains(last) else { return false }
        let words = line.split(separator: " ")
        guard words.count <= 6, let first = line.first(where: \.isLetter), first.isUppercase else { return false }
        let minorWords: Set<Substring> = ["a", "an", "and", "at", "for", "in", "of", "on", "or", "the", "to", "with"]
        return words.allSatisfy { word in
            minorWords.contains(word) || word.first(where: \.isLetter)?.isLowercase != true
        }
    }
}
