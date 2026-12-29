// The sizes of the table of matches: the largest letters with which every name shows whole and the table fills its room.
// Pure maths on measured words.

import UIKit

/// How the table of matches is laid out.
struct MatchesLayout: Equatable {
    /// The size of the letters, and whether they are the narrow ones.
    var letters: CGFloat
    var isNarrow: Bool
    /// The width of each column with the space around its names. The first is the names of the category that leads.
    var columns: [CGFloat]
    /// The height of the headings, and of each row.
    var head: CGFloat
    var row: CGFloat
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
    /// Every match is at least as high as a finger needs.
    static let leastRow: CGFloat = 44

    var width: CGFloat { columns.reduce(0, +) }
    var height: CGFloat { head + row * CGFloat(rowCount) }

    /// Measures words in the letters of a size, narrow or not.
    typealias Measure = (_ size: CGFloat, _ isNarrow: Bool) -> BoardTextMeasurer

    /// `names` are those of each column, its heading first. They wrap on up to three lines, then their letters get
    /// smaller, then narrow. Only when a name still doesn't fit do the columns slide. Rows that need more than `room`
    /// has make the table higher than it.
    init(_ names: [[String]], room: CGSize, measure: Measure = MatchesFont.measurer) {
        var tooHigh: MatchesLayout?
        for attempt in Self.letters(from: Self.largest) {
            let text = measure(attempt.size, attempt.isNarrow)
            guard let needs = Self.needs(names, text: text, most: room.width) else { continue }
            let spare = (room.width - needs.reduce(0, +)) / CGFloat(max(1, needs.count))
            let layout = MatchesLayout(names, columns: needs.map { $0 + spare }, attempt.size, attempt.isNarrow, text: text, height: room.height, slides: false)
            if layout.height <= room.height + 0.01 {
                self = layout
                return
            }
            if attempt.size <= Self.largestNarrow, tooHigh == nil { tooHigh = layout }
        }
        self = tooHigh ?? Self.sliding(names, room: room, measure: measure)
    }

    /// The letters to try, in turn.
    private static func letters(from largest: CGFloat) -> [(size: CGFloat, isNarrow: Bool)] {
        stride(from: largest, through: leastUsual, by: -1).map { ($0, false) }
            + stride(from: largestNarrow, through: least, by: -1).map { ($0, true) }
    }

    /// Beside the names at the left there is room for one whole column, unless even the smallest letters leave none.
    private static func sliding(_ names: [[String]], room: CGSize, measure: Measure) -> MatchesLayout {
        for (size, isNarrow) in letters(from: largestNarrow) {
            let text = measure(size, isNarrow)
            guard let needs = needs(names, text: text, most: .infinity),
                  (needs.first ?? 0) + (needs.dropFirst().max() ?? 0) <= room.width else { continue }
            let layout = MatchesLayout(names, columns: needs, size, isNarrow, text: text, height: room.height, slides: true)
            if layout.height <= room.height + 0.01 { return layout }
        }
        let text = measure(least, true)
        return MatchesLayout(names, columns: needs(names, text: text, most: .infinity) ?? [], least, true, text: text, height: room.height, slides: true)
    }

    /// The heights at these widths: the headings as high as they need, and rows that share the rest.
    private init(_ names: [[String]], columns: [CGFloat], _ letters: CGFloat, _ isNarrow: Bool, text: BoardTextMeasurer,
                 height: CGFloat, slides: Bool) {
        func high(_ names: [String], _ width: CGFloat) -> CGFloat {
            let lines = names.map { BoardTextFitting.lineCount(of: $0, width: width - Self.beside * 2, text: text) }.max() ?? 1
            return (CGFloat(max(1, lines)) * text.lineHeight + Self.above * 2).rounded(.up)
        }
        (self.letters, self.isNarrow, self.columns, self.slides) = (letters, isNarrow, columns, slides)
        rowCount = max(0, (names.first?.count ?? 1) - 1)
        head = zip(names, columns).map { high(Array($0.prefix(1)), $1) }.max() ?? 0
        let least = max(Self.leastRow, zip(names, columns).map { high(Array($0.dropFirst()), $1) }.max() ?? 0)
        row = max(least, (height - head) / CGFloat(max(1, rowCount)))
    }

    /// The least width of each column, or nil when they take more than `most` together.
    private static func needs(_ names: [[String]], text: BoardTextMeasurer, most: CGFloat) -> [CGFloat]? {
        var needs: [CGFloat] = [], sum: CGFloat = 0
        for column in names {
            // One point more, as the screen rounds a word's width.
            let need = BoardTextFitting.minimalWidth(for: column, lines: mostLines, text: text) + 1 + beside * 2
            sum += need
            guard sum <= most else { return nil }
            needs.append(need)
        }
        return needs
    }

    /// A name with its line breaks, in a column.
    func lines(of name: String, column: Int) -> String {
        BoardTextFitting.lines(of: name, width: columns[column] - Self.beside * 2, most: Self.mostLines,
                               text: MatchesFont.measurer(size: letters, isNarrow: isNarrow)).joined(separator: "\n")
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
