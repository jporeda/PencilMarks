// Reads names out of a pasted list. Pure text rules, no UI.

import Foundation

/// Finds what one edit of a field put in, and the names in it when it is a pasted list.
enum PastedNames {
    /// The names in a pasted text, or nil when it is not a list. A text with
    /// line breaks has one name per line. A text on one line is a list only
    /// when it has two or more commas, so "Smith, John" stays one name.
    static func names(in text: String) -> [String]? {
        let lines = text.split(whereSeparator: \.isNewline)
        if text.contains(where: \.isNewline) { return clean(lines) }
        guard text.count(where: { $0 == "," }) >= 2 else { return nil }
        return clean(text.split(separator: ","))
    }

    /// The text an edit put in, given the field before and after. Where that
    /// could be read two ways, the text is taken to be added at the end.
    static func inserted(from old: String, to new: String) -> String {
        if new.hasPrefix(old) { return String(new.dropFirst(old.count)) }
        if new.hasSuffix(old) { return String(new.dropLast(old.count)) }
        let start = zip(old, new).prefix { $0 == $1 }.count
        let end = zip(old.dropFirst(start).reversed(), new.dropFirst(start).reversed()).prefix { $0 == $1 }.count
        return String(new.dropFirst(start).dropLast(end))
    }

    private static func clean(_ parts: [Substring]) -> [String] {
        parts.map(withoutMarker).filter { !$0.isEmpty }
    }

    /// A line without the bullet, tick box or number it starts with. A dash
    /// or star is a bullet only before a space, and a number only when no
    /// digit follows its dot, so "-5" and "7.30 PM" stay as they are.
    private static func withoutMarker(_ line: Substring) -> String {
        let bullet = #/^(?:[•◦▪▫‣⁃●○■□☐☑☒✓✔]\s*|[-*+–—](?:\s+|$))/#
        let box = #/^\[[ xX]?\]\s*/#
        let number = #/^\d{1,3}[.)](?!\d)\s*/#
        var name = String(line).trimmed
        for marker in [bullet, box, number] {
            name = name.replacing(marker, with: "", maxReplacements: 1).trimmed
        }
        return name
    }
}
