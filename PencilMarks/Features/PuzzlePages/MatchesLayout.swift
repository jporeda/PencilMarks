// The sizes of the table of matches: every place as large as the others, filled as well as the names allow.
// Pure maths on measured words.

import UIKit

/// How the table of matches is laid out. The headings, the names at the left and the matches all have one size.
struct MatchesLayout: Equatable {
    /// The size of the letters, and whether they are the narrow ones.
    var letters: CGFloat
    var isNarrow: Bool
    /// The size of every place, with the space around its name.
    var place: CGSize
    var columnCount: Int
    /// The headings are one of them.
    var rowCount: Int
    /// The columns are wider together than the room, so they slide beside the names at the left.
    var slides: Bool

    /// The space at each side of a name, and over and under it: enough that the table's round corners cut no letter.
    static let beside: CGFloat = 4
    static let above: CGFloat = 5
    static let mostLines = 3
    static let largest: CGFloat = 24
    static let least: CGFloat = 11
    /// Smaller than this the letters are narrow ones, which can be larger in the same width and are easier to read.
    static let leastUsual: CGFloat = 13
    /// The largest narrow letters, and the largest where the table slides. Larger ones would only make it wider.
    static let largestNarrow: CGFloat = 15
    /// One name with a long word gets smaller letters by itself, down to these, before the columns slide.
    static let leastAlone: CGFloat = 8
    /// Every match is at least as high as a finger needs.
    static let leastRow: CGFloat = 44

    var width: CGFloat { place.width * CGFloat(columnCount) }
    var height: CGFloat { place.height * CGFloat(rowCount) }

    /// Measures words in the letters of a size, narrow or not.
    typealias Measure = (_ size: CGFloat, _ isNarrow: Bool) -> BoardTextMeasurer

    /// `names` are those of each column, its heading first. They wrap on up to three lines, then all letters get
    /// smaller, then narrow, then those of single long names. Only when one still doesn't fit do the columns slide.
    /// Rows that need more than `room` has make the table higher than it.
    init(_ names: [[String]], room: CGSize, measure: Measure = MatchesFont.measurer) {
        columnCount = max(1, names.count)
        rowCount = max(1, names.first?.count ?? 1)
        slides = false
        let all = Array(Set(names.joined()))
        place = CGSize(width: room.width / CGFloat(columnCount), height: max(Self.leastRow, room.height / CGFloat(rowCount)))
        let inside = place
        if let found = Self.letters(from: Self.largest).first(where: { size, isNarrow in
            let text = measure(size, isNarrow)
            return all.allSatisfy { Self.fits($0, in: inside, text: text) }
        }) {
            (letters, isNarrow) = found
            return
        }
        (letters, isNarrow) = (Self.least, true)
        let smallest = measure(Self.leastAlone, true)
        if all.allSatisfy({ Self.fits($0, in: inside, text: smallest) }) { return }
        slides = true
        // One whole column shows beside the names at the left, unless even the smallest letters leave no room for it.
        for (size, isNarrow) in Self.letters(from: Self.largestNarrow) {
            let needed = Self.needed(all, text: measure(size, isNarrow))
            guard needed.width * 2 <= room.width, needed.height <= place.height else { continue }
            (letters, self.isNarrow, place.width) = (size, isNarrow, needed.width)
            return
        }
        let needed = Self.needed(all, text: measure(Self.least, true))
        place = CGSize(width: needed.width, height: max(place.height, needed.height))
    }

    /// The letters to try, in turn.
    private static func letters(from largest: CGFloat) -> [(size: CGFloat, isNarrow: Bool)] {
        stride(from: largest, through: leastUsual, by: -1).map { ($0, false) }
            + stride(from: largestNarrow, through: least, by: -1).map { ($0, true) }
    }

    /// Whether a name shows whole in a place: no word broken, and no line too many.
    private static func fits(_ name: String, in place: CGSize, text: BoardTextMeasurer) -> Bool {
        let needed = needed([name], text: text, width: place.width)
        return needed.width <= place.width && needed.height <= place.height
    }

    /// The place these names need: as narrow as three lines allow, or as high as they are at a `width`.
    private static func needed(_ names: [String], text: BoardTextMeasurer, width: CGFloat? = nil) -> CGSize {
        // One point more, as the screen rounds a word's width.
        let narrowest = BoardTextFitting.minimalWidth(for: names, lines: mostLines, text: text) + 1 + beside * 2
        let inside = max(width ?? narrowest, narrowest) - beside * 2
        let lines = names.map { BoardTextFitting.lineCount(of: $0, width: inside, text: text) }.max() ?? 1
        return CGSize(width: narrowest, height: (CGFloat(max(1, lines)) * text.lineHeight + above * 2).rounded(.up))
    }

    /// The size of one name's letters: those of the table, or smaller for a long word.
    func letters(of name: String, measure: Measure = MatchesFont.measurer) -> CGFloat {
        stride(from: letters, through: min(letters, Self.leastAlone), by: -1)
            .first { Self.fits(name, in: place, text: measure($0, isNarrow)) } ?? letters
    }

    /// A name with its line breaks.
    func lines(of name: String, measure: Measure = MatchesFont.measurer) -> String {
        BoardTextFitting.lines(of: name, width: place.width - Self.beside * 2, most: Self.mostLines,
                               text: measure(letters(of: name, measure: measure), isNarrow)).joined(separator: "\n")
    }
}

/// The buttons over the table, one for each category: three in a row at most, and rows of nearly the same number.
/// Every row is as wide as the page, so with five the lower two are wider.
struct CategoryButtonsLayout: Equatable {
    /// The places of the categories in each row.
    var rows: [Range<Int>]
    var letters: CGFloat
    var isNarrow: Bool

    static let gap: CGFloat = 8
    static let height: CGFloat = 44
    /// The space at each side of a name.
    static let beside: CGFloat = 6
    static let largest: CGFloat = 17
    static let least: CGFloat = 9

    /// All names get letters of one size: the largest with which each shows whole on up to three lines.
    init(_ names: [String], width: CGFloat, measure: MatchesLayout.Measure = MatchesFont.measurer) {
        let rows = Self.rows(of: names.count)
        self.rows = rows
        let sizes: [(CGFloat, Bool)] = stride(from: Self.largest, through: 13, by: -1).map { ($0, false) }
            + stride(from: 15, through: Self.least, by: -1).map { ($0, true) }
        (letters, isNarrow) = sizes.first { size, isNarrow in
            let text = measure(size, isNarrow)
            return rows.allSatisfy { row in
                let inside = (width - Self.gap * CGFloat(row.count - 1)) / CGFloat(row.count) - Self.beside * 2
                return names[row].allSatisfy { name in
                    let needed = BoardTextFitting.minimalWidth(for: [name], lines: MatchesLayout.mostLines, text: text) + 1
                    let lines = BoardTextFitting.lineCount(of: name, width: inside, text: text)
                    return needed <= inside && CGFloat(lines) * text.lineHeight <= Self.height - 2
                }
            }
        } ?? (Self.least, true)
    }

    /// 3 is one row, 4 is two and two, 5 is three and two, 6 is three and three.
    static func rows(of count: Int) -> [Range<Int>] {
        let rowCount = max(1, (count + 2) / 3), upper = (count + rowCount - 1) / rowCount
        return stride(from: 0, to: count, by: max(1, upper)).map { $0..<min($0 + upper, count) }
    }
}

/// The letters of the table of matches.
enum MatchesFont {
    static func font(size: CGFloat, isNarrow: Bool, weight: UIFont.Weight) -> UIFont {
        .systemFont(ofSize: size, weight: weight, width: isNarrow ? .condensed : .standard)
    }

    /// Bold for every name, the widest that any is drawn, so that a column fits however its names look.
    static func measurer(size: CGFloat, isNarrow: Bool) -> BoardTextMeasurer {
        let font = font(size: size, isNarrow: isNarrow, weight: .bold)
        func width(_ text: String) -> CGFloat { (text as NSString).size(withAttributes: [.font: font]).width }
        return BoardTextMeasurer(lineHeight: font.lineHeight, spaceWidth: width(" "), wordWidth: width)
    }
}

/// Remembers the last layout, as a view asks for the same one again whenever it is drawn.
@MainActor
final class MatchesLayoutCache {
    private var last: (names: [[String]], room: CGSize, layout: MatchesLayout)?

    func layout(_ names: [[String]], room: CGSize) -> MatchesLayout {
        if let last, last.names == names, last.room == room { return last.layout }
        let layout = MatchesLayout(names, room: room)
        last = (names, room, layout)
        return layout
    }
}
