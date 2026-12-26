// The words that describe the board to VoiceOver, and how each kind of
// mark is drawn. Pure values, so both can be tested without a screen.

import CoreGraphics
import Foundation

/// What VoiceOver says about squares and blocks.
enum BoardDescriptions {
    /// The name of a square: its row item, then its column item.
    static func cellLabel(rowItem: String, columnItem: String) -> String {
        "\(rowItem), \(columnItem)"
    }

    /// The state of a square: its mark, then whether help added it and
    /// whether it is flagged as a mistake.
    static func cellValue(mark: EffectiveMark, isConflict: Bool) -> String {
        var parts: [String]
        switch mark.mark {
        case .blank: parts = ["blank"]
        case .no: parts = ["cross"]
        case .yes: parts = ["dot"]
        }
        if mark.isFromHelp && mark.mark != .blank { parts.append("added by help") }
        if isConflict { parts.append("mistake") }
        return parts.joined(separator: ", ")
    }

    /// Which block of the grid is open, counted from one, in the words
    /// shown and spoken: a block is called a "section".
    static func sectionPosition(index: Int, count: Int) -> String {
        "Section \(index + 1) of \(count)"
    }

    /// The name of a block: the category down its side, then the one across its top.
    static func blockLabel(rowCategory: String, columnCategory: String) -> String {
        "\(rowCategory) and \(columnCategory)"
    }
}

/// How one mark is drawn in a square of a given size. The person's own
/// marks are heavy and solid; marks from help are thinner, smaller and
/// (for a dot) hollow, so they differ in shape as well as in colour.
struct BoardMarkStyle: Equatable, Sendable {
    /// The width of the strokes.
    var lineWidth: CGFloat
    /// The side of the square area the mark is drawn in, centred in its square.
    var extent: CGFloat
    /// Whether a dot is filled in (the person's own) or only outlined (help's).
    var isFilled: Bool
    /// Whether the mark is drawn in the lighter colour.
    var isMuted: Bool

    init(isFromHelp: Bool, cell: CGFloat) {
        lineWidth = max(1, cell * (isFromHelp ? 0.045 : 0.1))
        extent = cell * (isFromHelp ? 0.34 : 0.5)
        isFilled = !isFromHelp
        isMuted = isFromHelp
    }
}
