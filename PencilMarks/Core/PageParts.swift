// The clues and the statements of one text, told apart by the headings over them.

import Foundation

/// What a page's text is taken to be.
enum PageContents: String, CaseIterable, Identifiable, Sendable {
    case clues, statements
    /// Clues, and statements from a line that says "Statements".
    case both

    var id: Self { self }

    var label: String {
        switch self {
        case .clues: "Clues"
        case .statements: "Statements"
        case .both: "Both"
        }
    }

    /// What a page seems to have: what its headings say, or statements when
    /// lines start with someone's name and a colon and none with a number or bullet.
    static func found(in text: String) -> PageContents {
        let parts = PageParts(text, as: .both)
        if parts.hasStatementsHeading { return parts.clues.trimmed.isEmpty ? .statements : .both }
        return ClueSplit.names.clues(in: text).count > 1 && ![.numbers, .bullets].contains(ClueSplit.found(in: text)) ? .statements : .clues
    }
}

/// A text in its two parts, without the headings.
struct PageParts: Equatable {
    private(set) var clues = ""
    private(set) var statements = ""
    private(set) var hasStatementsHeading = false

    /// Taken as clues, only what is under no "Statements" heading counts, and
    /// the other way round; without headings, or with nothing there, all of the text does.
    init(_ text: String, as contents: PageContents) {
        var isStatements = false
        var parts: (clues: [String], statements: [String]) = ([], [])
        for line in text.components(separatedBy: .newlines).map(\.trimmed) {
            if let kind = Self.heading(line) {
                if kind == .statement { hasStatementsHeading = true }
                isStatements = kind == .statement
            } else if isStatements {
                parts.statements.append(line)
            } else {
                parts.clues.append(line)
            }
        }
        let all = parts.clues + parts.statements
        switch contents {
        case .both: break
        case .clues: parts = (parts.clues.contains { !$0.isEmpty } ? parts.clues : all, [])
        case .statements: parts = ([], parts.statements.contains { !$0.isEmpty } ? parts.statements : all)
        }
        clues = parts.clues.joined(separator: "\n")
        statements = parts.statements.joined(separator: "\n")
    }

    /// What a line such as "Clues:", "CLUES & EVIDENCE" or "THE STATEMENTS" is the heading of; nil for any other line.
    static func heading(_ line: String) -> Clue.Kind? {
        // An "&" is sometimes read as an 8.
        guard line.wholeMatch(of: /(?i)(the )?[a-z]+( ?(&|\+|\/|,|8|and) ?(the )?[a-z]+)* ?:?/) != nil else { return nil }
        let words = line.lowercased().split { !$0.isLetter }.filter { !["the", "and"].contains($0) }
        guard let first = words.first, words.allSatisfy({ ["clues", "evidence", "hints", "statements"].contains($0) }) else { return nil }
        return first == "statements" && !words.contains("clues") ? .statement : .clue
    }

    /// The statements as lines for `Clue.init(line:)`. `split` says how they
    /// are told apart; nil uses the rule they seem to follow.
    func statementLines(split: ClueSplit? = nil) -> [String] {
        (split ?? .found(inStatements: statements)).clues(in: statements).map { Clue.line($0, kind: .statement) }
    }
}
