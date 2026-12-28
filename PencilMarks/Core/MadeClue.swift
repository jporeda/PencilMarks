// The clues of a puzzle the app made, kept as data beside the clue list so
// the app can check marks when asked. The answer is never kept with them.

import Foundation

/// One clue as the app made it. Kept even when the person deletes or
/// changes the clue in the list.
struct MadeClue: Codable, Hashable, Sendable {
    /// The id of the `Clue` in the list.
    var id: Clue.ID
    var clue: GridClue
    /// The words it was made with.
    var text: String

    /// Whether the clue in the list still says what it was made to say.
    func isUnchanged(_ clue: Clue) -> Bool {
        clue.text.trimmed == text.trimmed
    }
}

/// Why a puzzle can't be checked.
enum CheckBlocker: Hashable, Sendable {
    /// Typed in or scanned: there are only words.
    case plainText
    /// Made by the app before it kept clues as data.
    case madeEarlier
    /// The person changed the words of a made clue.
    case changedWords

    var text: String {
        switch self {
        case .plainText:
            "The app keeps your clues as plain text and can't work with them, so it can't check this puzzle."
        case .madeEarlier:
            "This puzzle was made before the app could check marks, so it can't be checked. New puzzles can."
        case .changedWords:
            "You changed the words of a clue, so the app can't check this puzzle. Put the words back to check again."
        }
    }

    /// What stops this puzzle being checked, or nil when nothing does.
    /// `made` is nil for a puzzle saved before made clues were kept, and
    /// empty for one typed in or scanned. Deleted, added and moved clues
    /// make no difference: the answer comes from the clues as made.
    static func blocker(made: [MadeClue]?, clues: [Clue], definition: GridDefinition) -> CheckBlocker? {
        guard let made else { return looksMade(clues, definition) ? .madeEarlier : .plainText }
        guard !made.isEmpty else { return .plainText }
        let isChanged = made.contains { original in
            clues.contains { $0.id == original.id && !original.isUnchanged($0) }
        }
        return isChanged ? .changedWords : nil
    }

    /// Whether a puzzle with no record of how it came about reads like one
    /// the app made: its categories are one theme's, or every clue is
    /// worded as a series' clues are. Only decides which reason is shown.
    private static func looksMade(_ clues: [Clue], _ definition: GridDefinition) -> Bool {
        let clues = clues.filter { $0.kind == .clue }
        guard !clues.isEmpty else { return false }
        let names = definition.categories.map(\.name)
        let isTheme = ThemeBank.all.contains { theme in
            let all = [theme.lead.name] + theme.others.map(\.name) + theme.ordered.map(\.name)
            return names.allSatisfy(all.contains)
        }
        return isTheme || clues.allSatisfy { clue in
            [" goes with ", " does not go with ", "No two of these go together: "]
                .contains { clue.text.contains($0) }
        }
    }
}
