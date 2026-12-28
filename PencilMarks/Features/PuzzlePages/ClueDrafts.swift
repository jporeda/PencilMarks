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
            return draft.trimmed
        case .text:
            let line = draft.components(separatedBy: .newlines)
                .map { $0.trimmingCharacters(in: .whitespaces) }
                .filter { !$0.isEmpty }
                .joined(separator: " ")
            return line.isEmpty ? original : line
        }
    }
}

/// Rules for new clues.
enum ClueDrafts {
    /// The clues to add for what is in the "new clue" field. One line is one
    /// clue, kept as typed; several lines (a paste) are split into clues.
    /// For a statement each has "Statement:" before it.
    static func newClues(from draft: String, kind: Clue.Kind = .clue) -> [String] {
        let text = draft.trimmed
        guard !text.isEmpty else { return [] }
        return (text.contains(where: \.isNewline) ? ClueTextParser.clues(from: text) : [text]).map { Clue.line($0, kind: kind) }
    }

    /// What to add when the "new clue" field changes, and what stays in it.
    /// Return adds the line before it, and what was typed since stays; a
    /// block of lines put into an empty field is a paste, added whole.
    static func taking(_ draft: String, was old: String, kind: Clue.Kind = .clue) -> (added: [String], rest: String) {
        guard draft.contains(where: \.isNewline) else { return ([], draft) }
        guard !old.isEmpty, draft.hasPrefix(old) else { return (newClues(from: draft, kind: kind), "") }
        let lines = draft.components(separatedBy: .newlines)
        return (lines.dropLast().flatMap { newClues(from: $0, kind: kind) }, lines.last ?? "")
    }
}

/// A clue with its place in the puzzle's whole list, counting from 1.
struct NumberedClue: Identifiable, Equatable {
    let number: Int
    let clue: Clue

    var id: Clue.ID { clue.id }

    /// The clues to list, always in number order. `ids` limits them to the
    /// clues about one name; nil lists them all.
    static func list(_ clues: [Clue], onlyIDs ids: Set<Clue.ID>? = nil, hidingDone: Bool = false) -> [NumberedClue] {
        clues.enumerated()
            .map { NumberedClue(number: $0.offset + 1, clue: $0.element) }
            .filter { ids?.contains($0.id) ?? true }
            .filter { !(hidingDone && $0.clue.state == .done) }
    }

    /// The heading of the clues with one name in them: "2 clues mention
    /// Hall", or "2 clues and 1 statement mention Hall".
    static func title(of clues: [Clue], about name: String) -> String {
        let statements = clues.count { $0.kind == .statement }
        guard statements > 0 else { return title(count: clues.count, about: name) }
        return ClueCount.words(clues: clues.count - statements, statements: statements)
            + (clues.count == 1 ? " mentions \(name)" : " mention \(name)")
    }

    static func title(count: Int, about name: String) -> String {
        switch count {
        case 0: "No clues mention \(name)"
        case 1: "1 clue mentions \(name)"
        default: "\(count) clues mention \(name)"
        }
    }
}
