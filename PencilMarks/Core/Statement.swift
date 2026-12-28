// Statements: what the people of a puzzle say, which the person finds to be
// true or false. They are listed after the clues, in the same numbered list.

import Foundation

/// What the person has marked a statement as. Only the person sets it.
enum StatementTruth: String, Codable, CaseIterable, Sendable {
    case notMarked, isTrue, isFalse

    var word: String {
        switch self {
        case .notMarked: "Not marked"
        case .isTrue: "True"
        case .isFalse: "False"
        }
    }
}

extension Clue {
    /// The two kinds of entry in a puzzle's list.
    enum Kind: CaseIterable, Hashable, Sendable {
        case clue, statement

        /// "Clue" or "Statement".
        var name: String { self == .clue ? "Clue" : "Statement" }
    }

    /// What stands before a statement's words, wherever they are shown, typed or read.
    static let statementPrefix = "Statement: "

    var kind: Kind { truth == nil ? .clue : .statement }

    /// The words as every screen shows them, with "Statement: " before a statement's.
    var shownText: String { truth == nil ? text : Self.statementPrefix + text }

    /// How far the person is with it: "Done" for a clue, "True" for a statement.
    var stateWord: String { truth?.word ?? state.shown.word }

    /// The person has done something with it: any state but not done, or true or false.
    var isMarked: Bool { truth.map { $0 != .notMarked } ?? (state != .notDone) }

    /// An entry from a line of text: a statement when "Statement:" is before its words, or else a clue.
    init(line: String) {
        let words = Self.statementWords(of: line)
        self.init(text: words ?? line, truth: words == nil ? nil : .notMarked)
    }

    /// The words after "Statement:", or nil when the line doesn't start with it and go on.
    static func statementWords(of line: String) -> String? {
        line.wholeMatch(of: /(?i)\s*statement ?: *(\S.*)/.dotMatchesNewlines()).map { String($0.1) }
    }

    /// The line of an entry of this kind, for `init(line:)` to read.
    static func line(_ words: String, kind: Kind) -> String {
        kind == .clue || words.trimmed.isEmpty ? words : statementPrefix + (statementWords(of: words) ?? words)
    }

    /// The clues, then the statements, each in the order they were in.
    static func inOrder(_ entries: [Clue]) -> [Clue] {
        entries.filter { $0.kind == .clue } + entries.filter { $0.kind == .statement }
    }

    /// Reads a puzzle's list from its two stored parts. `statements` is nil when it has none.
    static func list(clues: Data, statements: Data?, decoder: JSONDecoder = JSONDecoder()) throws -> [Clue] {
        try decoder.decode([Clue].self, from: clues)
            + (statements.map { try decoder.decode([Clue].self, from: $0) } ?? [])
    }
}

/// Words for how many clues and statements there are.
enum ClueCount {
    /// "10 clues", "5 statements" or "10 clues and 5 statements"; "0 clues" for none.
    static func words(_ lines: [String]) -> String {
        let statements = lines.count { Clue.statementWords(of: $0) != nil }
        return words(clues: lines.count - statements, statements: statements)
    }

    static func words(clues: Int, statements: Int) -> String {
        OrganizeWording.list([
            clues > 0 || statements == 0 ? OrganizeWording.count(clues, "clue") : nil,
            statements > 0 ? OrganizeWording.count(statements, "statement") : nil
        ].compactMap(\.self))
    }
}
