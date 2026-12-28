// Turns the text a person has checked into a puzzle draft: a title when the
// page has an obvious heading, the clues and the statements. Categories are left blank.

import Foundation

/// Builds a `PuzzleDraft` from imported text. The grid is never guessed.
/// `split` says how the clues are told apart, and `statementSplit` the
/// statements; nil uses the rule the text seems to follow.
enum ImportDraftBuilder {
    static func draft(from text: String, as contents: PageContents = .both, split: ClueSplit? = nil,
                      statementSplit: ClueSplit? = nil) -> PuzzleDraft {
        var lines = text.components(separatedBy: .newlines)
            .map(\.trimmed)
        var draft = PuzzleDraft.blank()
        // Taken as one kind, the title may also be under the heading.
        if let index = lines.firstIndex(where: { !$0.isEmpty && (contents == .both || PageParts.heading($0) == nil) }),
           PageParts.heading(lines[index]) == nil,
           isTitle(lines[index], followedBy: lines[(index + 1)...].filter { PageParts.heading($0) == nil }) {
            draft.title = lines.remove(at: index)
        }
        let parts = PageParts(lines.joined(separator: "\n"), as: contents)
        draft.clueTexts = (split ?? .found(in: parts.clues)).clues(in: parts.clues) + parts.statementLines(split: statementSplit)
        return draft
    }

    /// A heading is obvious only when numbered or bulleted clues, or four lines or more, follow and the first line
    /// is short, unnumbered, has no closing punctuation and is written in
    /// capitals or title case.
    private static func isTitle(_ line: String, followedBy rest: [String]) -> Bool {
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
