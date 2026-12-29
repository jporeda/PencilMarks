// Puts pieces of text found on a page into the order a person reads them,
// including pages with clues in two or more columns.

import Foundation

/// A piece of text and where it is on the page, in fractions of the page
/// measured from the top left corner.
struct ImportTextBox: Hashable, Sendable {
    var text: String
    var x: Double
    var y: Double
    var width: Double
    var height: Double
    /// The words may well have been read wrong.
    var isUnclear = false
    /// The letters and numbers of a second reading, when that differs; it tells which of the words are unclear.
    var otherReading: String?

    var maxX: Double { x + width }
    var midY: Double { y + height / 2 }
    /// How wide one of its letters is, on average.
    var letterWidth: Double { width / Double(max(text.count, 1)) }
}

/// Orders text boxes into lines.
enum ImportReadingOrder {
    /// The page's lines, top to bottom and column by column. Pieces side by
    /// side in one row become one line.
    static func lines(from boxes: [ImportTextBox]) -> [String] {
        guard let left = boxes.map(\.x).min(), let right = boxes.map(\.maxX).max() else { return [] }
        let span = right - left
        // A line across most of the text with nothing beside it (a heading, say)
        // divides the page into bands that may each have their own columns.
        let dividers = boxes.filter { box in
            box.width > span * 0.6 && !boxes.contains { $0 != box && sameRow($0, box) }
        }.sorted { $0.midY < $1.midY }
        if !dividers.isEmpty, dividers.count < boxes.count {
            var others = boxes.filter { !dividers.contains($0) }
            var result: [String] = []
            for divider in dividers {
                let above = others.filter { $0.midY < divider.midY }
                others.removeAll { $0.midY < divider.midY }
                result += lines(from: above)
                result.append(divider.text)
            }
            return result + lines(from: others)
        }
        if let (first, second) = columns(in: boxes, span: span) {
            return lines(from: first) + lines(from: second)
        }
        return rows(from: boxes)
    }

    /// Splits at the widest empty vertical strip that has real text on both
    /// sides. A narrow column of clue numbers does not count as real text.
    private static func columns(in boxes: [ImportTextBox], span: Double) -> ([ImportTextBox], [ImportTextBox])? {
        let sorted = boxes.sorted { $0.x < $1.x }
        var reach = sorted.first?.maxX ?? 0
        var best: (gap: Double, index: Int)?
        for index in sorted.indices.dropFirst() {
            let gap = sorted[index].x - reach
            if gap > 0.015, gap > (best?.gap ?? 0),
               isColumn(sorted[..<index], span: span), isColumn(sorted[index...], span: span) {
                best = (gap, index)
            }
            reach = max(reach, sorted[index].maxX)
        }
        guard let best else { return nil }
        return (Array(sorted[..<best.index]), Array(sorted[best.index...]))
    }

    private static func isColumn(_ boxes: ArraySlice<ImportTextBox>, span: Double) -> Bool {
        guard boxes.count >= 3 else { return false }
        let widths = boxes.map(\.width).sorted()
        return widths[widths.count / 2] >= span * 0.2
    }

    private static func sameRow(_ first: ImportTextBox, _ second: ImportTextBox) -> Bool {
        abs(first.midY - second.midY) < min(first.height, second.height) * 0.5
    }

    private static func rows(from boxes: [ImportTextBox]) -> [String] {
        var rows: [[ImportTextBox]] = []
        for box in boxes.sorted(by: { $0.midY < $1.midY }) {
            if let anchor = rows.last?.first, sameRow(box, anchor) {
                rows[rows.count - 1].append(box)
            } else {
                rows.append([box])
            }
        }
        return rows.map { row in row.sorted { $0.x < $1.x }.map(\.text).joined(separator: " ") }
    }
}

extension ImportTextBox {
    /// The letters and numbers of a text, by which two readings are compared.
    static func key(_ text: String) -> String { text.lowercased().filter { $0.isLetter || $0.isNumber } }

    /// Whether another reading of the page has the same letters and numbers at this place.
    func isReadTheSame(in others: [ImportTextBox]) -> Bool { reading(in: others) == Self.key(text) }

    /// Marks the line as unclear when another reading of the page differs.
    mutating func compare(with others: [ImportTextBox]) {
        let other = reading(in: others)
        guard !isUnclear, other != Self.key(text) else { return }
        isUnclear = true
        otherReading = other
    }

    /// The letters and numbers another reading of the page has at this place.
    private func reading(in others: [ImportTextBox]) -> String {
        let there = others.filter { other in
            let width = min(maxX, other.maxX) - max(x, other.x)
            let height = min(y + self.height, other.y + other.height) - max(y, other.y)
            return width > other.width * 0.5 && height > min(self.height, other.height) * 0.5
        }
        return Self.key(there.sorted { $0.x < $1.x }.map(\.text).joined())
    }
}
