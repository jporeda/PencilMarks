// Tidies text read from a page before it is split into clues: page numbers and
// stray marks are dropped, bullets are made alike and split words are joined.

import Foundation

/// Cleans recognized text so that `ClueSplit` can split it well.
enum ImportTextCleaner {
    /// The text with one tidied line per line. Run it once on freshly read
    /// text, not on text the person has edited.
    static func clean(_ text: String) -> String {
        var lines = text.components(separatedBy: .newlines)
            .map(normalizedSpaces)
            .filter { !$0.isEmpty }
        lines = withoutPageNumbers(lines)
        lines = lines.filter { !isStrayMark($0) }
        lines = evenBullets(lines)
        lines = joiningDecimalLines(lines)
        return joiningSplitWords(lines).joined(separator: "\n")
    }

    /// Whether a line starts with a clue number.
    static func startsWithNumber(_ line: String) -> Bool {
        line.firstMatch(of: /^\(?\d{1,3}[.):]/) != nil
    }

    private static func normalizedSpaces(_ line: String) -> String {
        line.split(whereSeparator: { $0.isWhitespace || $0 == "\u{200B}" })
            .joined(separator: " ")
            // "1 ." is read back as "1."
            .replacing(/^(\d{1,3}) ([.):])(?= |$)/) { "\($0.1)\($0.2)" }
            // The word "I" between two others is often read as an upright line.
            .replacing(/(\p{L}[,;:]?) \| (?=\p{Ll})/) { "\($0.1) I " }
    }

    /// Drops "Page 12" and "- 12 -" lines. A bare number is dropped at the top
    /// or bottom of the text, or after a finished sentence; in the middle of a
    /// sentence it belongs to the clue.
    private static func withoutPageNumbers(_ lines: [String]) -> [String] {
        var kept: [String] = []
        for (index, line) in lines.enumerated() {
            if line.wholeMatch(of: /(?i)(page|p\.) ?\d{1,4}( of \d{1,4})?/) != nil { continue }
            if line.wholeMatch(of: /[-–—|•] ?\d{1,4} ?[-–—|•]/) != nil { continue }
            if line.wholeMatch(of: /\d{1,4}/) != nil {
                let atEdge = index == 0 || index == lines.count - 1
                let afterSentence = kept.last?.last.map { ".!?\"”)".contains($0) } ?? true
                if atEdge || afterSentence { continue }
            }
            kept.append(line)
        }
        return kept
    }

    /// A line holding one character, or no letters or digits at all.
    private static func isStrayMark(_ line: String) -> Bool {
        if !line.contains(where: { $0.isLetter || $0.isNumber }) { return true }
        return line.count == 1 && !(line.first?.isNumber ?? false)
    }

    /// Makes every bullet "• ", so all the marks a page or its reading uses
    /// look the same. A hollow bullet is often read as the letter o.
    private static func evenBullets(_ lines: [String]) -> [String] {
        let bullet = /^(?:[•●○◦▪▫■□‣∙·◆◇►▶➤✓✔] ?|[*\-–—] )/
        let hollow = /^o (?=\p{Lu})/
        let hasHollow = lines.filter { $0.firstMatch(of: hollow) != nil }.count > 1
        return lines.map { line in
            guard let match = line.firstMatch(of: bullet) ?? (hasHollow ? line.firstMatch(of: hollow) : nil) else { return line }
            let rest = String(line[match.range.upperBound...])
            return startsWithNumber(rest) ? rest : "• \(rest)"
        }
        .filter { $0.trimmed != "•" }
    }

    /// In numbered text, a wrapped line that begins "3.5" or "4:30" would look
    /// like a new clue, so it is put back on the line before it.
    private static func joiningDecimalLines(_ lines: [String]) -> [String] {
        guard lines.contains(where: { $0.firstMatch(of: /^\(?\d{1,3}[.):](?!\d)/) != nil }) else { return lines }
        var result: [String] = []
        for line in lines {
            if !result.isEmpty, line.firstMatch(of: /^\d{1,3}[.:]\d/) != nil {
                result[result.count - 1] += " " + line
            } else {
                result.append(line)
            }
        }
        return result
    }

    /// Joins a word hyphenated across two lines. The hyphen is kept when the
    /// second part starts with a capital, as in a double-barrelled name.
    private static func joiningSplitWords(_ lines: [String]) -> [String] {
        var result: [String] = []
        for line in lines {
            guard let previous = result.last,
                  let mark = previous.last, "-\u{2010}\u{00AD}¬".contains(mark),
                  previous.dropLast().last?.isLetter == true,
                  let next = line.first, next.isLetter else {
                result.append(line)
                continue
            }
            let keepsHyphen = next.isUppercase && mark != "\u{00AD}" && mark != "¬"
            result[result.count - 1] = String(keepsHyphen ? previous[...] : previous.dropLast()) + line
        }
        return result.map { $0.replacingOccurrences(of: "\u{00AD}", with: "") }
    }
}
