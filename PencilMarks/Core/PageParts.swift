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

    init(_ text: String, as contents: PageContents) {
        var isStatements = contents == .statements
        var parts: (clues: [String], statements: [String]) = ([], [])
        for line in text.components(separatedBy: .newlines).map(\.trimmed) {
            if let kind = Self.heading(line) {
                if kind == .statement { hasStatementsHeading = true }
                if contents == .both { isStatements = kind == .statement }
            } else if isStatements {
                parts.statements.append(line)
            } else {
                parts.clues.append(line)
            }
        }
        clues = parts.clues.joined(separator: "\n")
        statements = parts.statements.joined(separator: "\n")
    }

    /// What a line such as "Clues:" or "THE STATEMENTS" is the heading of; nil for any other line.
    static func heading(_ line: String) -> Clue.Kind? {
        if line.wholeMatch(of: /(?i)(the )?clues ?:?/) != nil { return .clue }
        return line.wholeMatch(of: /(?i)(the )?statements ?:?/) != nil ? .statement : nil
    }

    /// The statements as lines for `Clue.init(line:)`. `split` says how they
    /// are told apart; nil uses the rule they seem to follow.
    func statementLines(split: ClueSplit? = nil) -> [String] {
        (split ?? .found(inStatements: statements)).clues(in: statements).map { Clue.line($0, kind: .statement) }
    }
}
