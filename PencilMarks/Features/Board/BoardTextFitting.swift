// Works out how much room names need on the board: how many lines a name
// takes at a width, and the narrowest width that keeps names to a number
// of lines without breaking a word. Pure maths on measured word widths.

import CoreGraphics
import Foundation

/// The measurements of one font that fitting names needs.
struct BoardTextMeasurer {
    /// The height of one line of text.
    var lineHeight: CGFloat
    /// The width of a space between two words.
    var spaceWidth: CGFloat
    /// The width of one word (text with no spaces).
    var wordWidth: (String) -> CGFloat
}

/// Fits names into the room beside the squares.
enum BoardTextFitting {
    /// The words of a name, split at spaces and line breaks.
    static func words(of name: String) -> [String] {
        name.split(whereSeparator: \.isWhitespace).map(String.init)
    }

    /// The width of a name on one line.
    static func singleLineWidth(of name: String, text: BoardTextMeasurer) -> CGFloat {
        let widths = words(of: name).map(text.wordWidth)
        return widths.reduce(0, +) + text.spaceWidth * CGFloat(max(0, widths.count - 1))
    }

    /// How many lines a name takes when wrapped at a width. A word wider
    /// than the width is broken across as many lines as it needs.
    static func lineCount(of name: String, width: CGFloat, text: BoardTextMeasurer) -> Int {
        guard width > 0 else { return Int.max }
        var lines = 1
        var used: CGFloat = 0
        for word in words(of: name).map(text.wordWidth) {
            if word > width {
                if used > 0 { lines += 1 }
                lines += Int((word / width).rounded(.up)) - 1
                used = width
            } else if used == 0 {
                used = word
            } else if used + text.spaceWidth + word <= width {
                used += text.spaceWidth + word
            } else {
                lines += 1
                used = word
            }
        }
        return lines
    }

    /// The narrowest width at which every name takes at most `lines` lines
    /// and no word is broken. Never narrower than the widest single word.
    static func minimalWidth(for names: [String], lines: Int, text: BoardTextMeasurer) -> CGFloat {
        let widestWord = names.flatMap(words(of:)).map(text.wordWidth).max() ?? 0
        let widestName = names.map { singleLineWidth(of: $0, text: text) }.max() ?? 0
        guard lines > 1 else { return widestName.rounded(.up) }
        // The answer is always the width of some run of neighbouring words
        // of one name, so try those, narrowest first.
        let candidates = names.flatMap { runWidths(of: $0, text: text) }
            .filter { $0 >= widestWord && $0 < widestName }
            .sorted()
        let narrowest = candidates.first { width in
            names.allSatisfy { lineCount(of: $0, width: width, text: text) <= lines }
        }
        return (narrowest ?? widestName).rounded(.up)
    }

    /// The width of every run of neighbouring words in a name.
    private static func runWidths(of name: String, text: BoardTextMeasurer) -> [CGFloat] {
        let widths = words(of: name).map(text.wordWidth)
        var runs: [CGFloat] = []
        for start in widths.indices {
            var run: CGFloat = 0
            for end in start..<widths.count {
                run += widths[end] + (end > start ? text.spaceWidth : 0)
                runs.append(run)
            }
        }
        return runs
    }

    /// The height a name needs when wrapped at a width.
    static func height(of name: String, width: CGFloat, text: BoardTextMeasurer) -> CGFloat {
        CGFloat(lineCount(of: name, width: width, text: text)) * text.lineHeight
    }
}
