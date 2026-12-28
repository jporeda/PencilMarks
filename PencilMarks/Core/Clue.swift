// A puzzle's clues, and how pasted or scanned text is split into clues.

import Foundation

/// How far the person is with a clue. Only the person sets it.
enum ClueState: String, Codable, Sendable {
    case notDone, partlyDone, done

    var word: String {
        switch self {
        case .notDone: "Not done"
        case .partlyDone: "Partly done"
        case .done: "Done"
        }
    }

    /// The state the screens show: they don't tell partly done from not done.
    var shown: ClueState { self == .partlyDone ? .notDone : self }
}

/// One clue of a puzzle, with the person's working notes on it. A statement
/// (`Statement.swift`) is one too, with a `truth` in place of a state.
struct Clue: Codable, Hashable, Identifiable, Sendable {
    var id: UUID
    var text: String
    /// The person has finished with this clue.
    var isDone: Bool
    /// The person has marked this clue as partly done.
    var isHighlighted: Bool
    /// The person's note on this clue. Empty when there is none.
    var note: String
    /// What a statement is marked as; nil for a clue.
    var truth: StatementTruth?

    init(id: UUID = UUID(), text: String, isDone: Bool = false,
         isHighlighted: Bool = false, note: String = "", truth: StatementTruth? = nil) {
        self.id = id
        self.text = text
        self.isDone = isDone
        self.isHighlighted = isHighlighted
        self.note = note
        self.truth = truth
    }

    /// Done, partly done or neither. Setting it settles both stored flags. A
    /// statement is never done, so it is never hidden or passed over.
    var state: ClueState {
        get { kind == .statement ? .notDone : isDone ? .done : isHighlighted ? .partlyDone : .notDone }
        set {
            guard kind == .clue else { return }
            isDone = newValue == .done
            isHighlighted = newValue == .partlyDone
        }
    }
}

/// Splits a block of text into separate clues.
enum ClueTextParser {
    /// Splits text into clue texts. A line that starts with a number
    /// ("1.", "2)", "(3)", "4:") starts a new clue and the number is
    /// removed; other lines continue the clue before them. When no line is
    /// numbered but the first has a bullet, bullets start the clues instead.
    /// Without either, every non-empty line is its own clue. A line that
    /// starts with "Statement:" is always one of its own, and what follows a
    /// line that says "Statements" are statements.
    static func clues(from text: String) -> [String] {
        let parts = PageParts(text, as: .both)
        guard parts.hasStatementsHeading else { return entries(from: text) }
        return entries(from: parts.clues) + parts.statementLines()
    }

    private static func entries(from text: String) -> [String] {
        let lines = text.components(separatedBy: .newlines)
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }
        let numbered = lines.map { strippingNumber(from: $0) }
        guard numbered.contains(where: { $0 != nil }) else {
            let hasBullet = lines.first.map { ClueSplit.found(in: $0) == .bullets } ?? false
            return hasBullet ? ClueSplit.bullets.clues(in: text) : lines
        }
        var result: [String] = []
        for (line, stripped) in zip(lines, numbered) {
            if let stripped {
                result.append(stripped)
            } else if result.isEmpty || Clue.statementWords(of: line) != nil {
                result.append(line)
            } else if result[result.count - 1].isEmpty {
                result[result.count - 1] = line
            } else {
                result[result.count - 1] += " " + line
            }
        }
        return result.filter { !$0.isEmpty }
    }

    /// The line without its leading clue number, or nil when the line does
    /// not start with one. The number must be followed by a space or end
    /// the line, so a time ("9:00") or a decimal ("1.5") is not a clue number.
    private static func strippingNumber(from line: String) -> String? {
        guard let match = line.firstMatch(of: /^\(?(\d{1,3})[.):]\)?(?:\s+(.*))?$/) else { return nil }
        return String(match.2 ?? "")
    }
}
