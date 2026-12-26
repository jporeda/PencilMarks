// The pure rules for clue text while it is being typed, and the "done" count,
// kept apart from the views so they can be unit tested.

import Foundation

/// A clue's text or note while it is being edited in place. Every change is
/// saved at once, so nothing is lost if the editor disappears.
struct ClueEdit: Equatable {
    /// Which part of the clue is being edited.
    enum Part: Hashable {
        case text
        case note
    }

    let id: Clue.ID
    let part: Part
    /// The value when editing started.
    let original: String
    /// What is in the field now.
    var draft: String

    init(clue: Clue, part: Part) {
        id = clue.id
        self.part = part
        original = part == .text ? clue.text : clue.note
        draft = original
    }

    /// What the puzzle should hold for the current draft. A clue's text is
    /// one line and is never left empty: an emptied field keeps the original.
    var valueToSave: String {
        switch part {
        case .note:
            return draft.trimmingCharacters(in: .whitespacesAndNewlines)
        case .text:
            let line = draft.components(separatedBy: .newlines)
                .map { $0.trimmingCharacters(in: .whitespaces) }
                .filter { !$0.isEmpty }
                .joined(separator: " ")
            return line.isEmpty ? original : line
        }
    }
}

/// Rules for new clues and the progress line.
enum ClueDrafts {
    /// The clues to add for what is in the "new clue" field. One line is one
    /// clue, kept as typed; several lines (a paste) are split into clues.
    static func newClues(from draft: String) -> [String] {
        let text = draft.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return [] }
        return text.contains(where: \.isNewline) ? ClueTextParser.clues(from: text) : [text]
    }

    /// For example "3 of 7 done".
    static func progress(of clues: [Clue]) -> String {
        "\(clues.filter(\.isDone).count) of \(clues.count) done"
    }
}
