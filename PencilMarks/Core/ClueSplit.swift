// Where one clue ends and the next starts in text read from a page: the
// rule found for the page, and the others the person can choose.

import Foundation

/// How the clues of one import are told apart. One rule holds for the whole
/// import: when clues have numbers, a line without one is never a clue.
enum ClueSplit: String, CaseIterable, Codable, Identifiable, Sendable {
    case numbers, bullets, names, lines, sentences, emptyLines

    var id: Self { self }

    /// What starts a clue, after "Each clue starts with".
    var label: String {
        switch self {
        case .numbers: "A number"
        case .bullets: "A bullet"
        case .names: "A name and a colon"
        case .lines: "A new line"
        case .sentences: "A new sentence"
        case .emptyLines: "An empty line"
        }
    }

    /// The rule a page seems to follow. Numbers or bullets need two lines
    /// that have them, or one at the start; the more common of them wins.
    /// Without either, lines that mostly end in the middle of a sentence are
    /// wrapped, so sentences tell the clues apart better than lines do.
    static func found(in text: String) -> ClueSplit {
        let lines = lines(of: text)
        func count(_ split: ClueSplit) -> Int {
            let marked = split.starts(in: lines).compactMap(\.self).count
            return marked > 1 || (marked == 1 && split.starts(in: Array(lines.prefix(1)))[0] != nil) ? marked : 0
        }
        let numbers = count(.numbers), bullets = count(.bullets)
        if numbers == 0, bullets == 0 {
            let ended = lines.filter(endsSentence).count
            return ended > 1 && ended * 4 < lines.count * 3 && lines.last.map(endsSentence) == true ? .sentences : .lines
        }
        return numbers >= bullets ? .numbers : .bullets
    }

    /// The rule for statements: a name and a colon where lines start with them, or else as for clues.
    static func found(inStatements text: String) -> ClueSplit {
        ClueSplit.names.clues(in: text).count > 1 ? .names : found(in: text)
    }

    /// The clues in a text, without their numbers and bullets.
    func clues(in text: String) -> [String] {
        switch self {
        case .numbers, .bullets, .names:
            let lines = Self.lines(of: text)
            var clues: [[String]] = []
            for (line, start) in zip(lines, starts(in: lines)) {
                if let start {
                    clues.append([start])
                } else if !clues.isEmpty {
                    clues[clues.count - 1].append(line)
                }
            }
            return Self.joined(clues)
        case .lines:
            return Self.lines(of: text).map(Self.withoutMark).filter { !$0.isEmpty }
        case .sentences:
            return Self.sentences(in: Self.lines(of: text).map(Self.withoutMark).joined(separator: " "))
        case .emptyLines:
            let lines = text.components(separatedBy: .newlines).map(\.trimmed)
            return Self.joined(lines.split(separator: "").map { block in
                [Self.withoutMark(block.first ?? "")] + block.dropFirst()
            })
        }
    }

    /// The lines before the first number, bullet or name, which are in no clue.
    func linesLeftOut(of text: String) -> [String] {
        guard [.numbers, .bullets, .names].contains(self) else { return [] }
        let lines = Self.lines(of: text)
        return zip(lines, starts(in: lines)).prefix { $1 == nil }.map(\.0)
    }

    // MARK: Marks

    /// For each line, what follows its number or bullet, or nil when it has none. A name stays.
    private func starts(in lines: [String]) -> [String?] {
        if self == .names { return lines.map(Self.named) }
        guard self == .numbers else { return lines.map(Self.afterBullet) }
        var last = 0
        return lines.map { line in
            if let match = line.firstMatch(of: /^\(?(\d{1,3})[.):]\)?(?:\s+(.*))?$/) {
                last = Int(match.1) ?? last
                return String(match.2 ?? "")
            }
            // The next number, read without its dot: "3 Ben left."
            if let match = line.wholeMatch(of: /(\d{1,3})[,;]? +(\p{Lu}.*)/), Int(match.1) == last + 1 {
                last += 1
                return String(match.2)
            }
            // A 1 read as a letter.
            if last == 0, let match = line.wholeMatch(of: /[lI|][.)] +(.+)/) {
                last = 1
                return String(match.1)
            }
            return nil
        }
    }

    /// The line, when it starts with who says it: up to five words in capitals or title case, and a colon.
    private static func named(_ line: String) -> String? {
        let line = withoutMark(line)
        guard let match = line.firstMatch(of: /^(\p{Lu}[^:!?()]{0,39}):(?:\s|$)/) else { return nil }
        let small: Set<Substring> = ["the", "of", "and", "de", "van", "von", "la"]
        let words = match.1.split(separator: " ")
        return words.count <= 5 && words.allSatisfy { small.contains($0) || $0.first(where: \.isLetter)?.isLowercase != true } ? line : nil
    }

    private static func afterBullet(_ line: String) -> String? {
        line.firstMatch(of: /^(?:[•●○◦▪▫■□‣∙·◆◇►▶➤✓✔]\s*|[*\-–—]\s+)/).map { String(line[$0.range.upperBound...]) }
    }

    private static func withoutMark(_ line: String) -> String {
        afterBullet(line) ?? ClueSplit.numbers.starts(in: [line])[0] ?? line
    }

    // MARK: Text

    private static func endsSentence(_ line: String) -> Bool { line.firstMatch(of: /[.!?]["”’')]*$/) != nil }

    private static func lines(of text: String) -> [String] {
        text.components(separatedBy: .newlines).map(\.trimmed).filter { !$0.isEmpty }
    }

    private static func joined(_ clues: [[String]]) -> [String] {
        clues.map { $0.filter { !$0.isEmpty }.joined(separator: " ") }.filter { !$0.isEmpty }
    }

    /// Splits after a full stop, question or exclamation mark that a capital
    /// or a quotation mark follows, but not after a title or an initial.
    private static func sentences(in text: String) -> [String] {
        let titles: Set = ["mr.", "mrs.", "ms.", "dr.", "prof.", "st.", "rev.", "capt.", "col.", "gen.", "sgt.", "lt.", "sr.", "jr."]
        var result: [String] = []
        var open: [Substring] = []
        let words = text.split(separator: " ")
        for (index, word) in words.enumerated() {
            open.append(word)
            let bare = word.trimmingCharacters(in: CharacterSet(charactersIn: "\"”’')"))
            let ends = bare.last.map { ".!?".contains($0) } ?? false
            let isShort = titles.contains(bare.lowercased()) || bare.wholeMatch(of: /\p{Lu}\./) != nil
            let next = words.indices.contains(index + 1) ? words[index + 1].first : nil
            let startsNext = next.map { $0.isUppercase || $0.isNumber || "\"“‘(".contains($0) } ?? true
            if ends, !isShort, startsNext {
                result.append(open.joined(separator: " "))
                open = []
            }
        }
        return open.isEmpty ? result : result + [open.joined(separator: " ")]
    }
}
