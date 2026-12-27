// The words that describe the grid to VoiceOver, and how each kind of mark
// is drawn. Pure values, so both can be tested without a screen.

import CoreGraphics
import Foundation

/// What VoiceOver says about squares.
enum BoardDescriptions {
    /// The name of a square: its row item, then its column item.
    static func cellLabel(rowItem: String, columnItem: String) -> String {
        "\(rowItem), \(columnItem)"
    }

    /// The state of a square: its mark, whether help added it, and whether
    /// it is shown as wrong.
    static func cellValue(mark: EffectiveMark, isWrong: Bool) -> String {
        var parts: [String]
        switch mark.mark {
        case .blank: parts = ["blank"]
        case .no: parts = ["cross"]
        case .yes: parts = ["match"]
        }
        if mark.isFromHelp && mark.mark != .blank { parts.append("added by help") }
        if isWrong { parts.append("marked red") }
        return parts.joined(separator: ", ")
    }
}

/// How one mark is drawn in a square. The person's own marks are heavy and
/// solid; marks from help are thinner, smaller and (for a match) hollow, so
/// they differ in shape as well as in color.
struct BoardMarkStyle: Equatable, Sendable {
    /// The width of the strokes.
    var lineWidth: CGFloat
    /// The side of the area the mark is drawn in, in the middle of its square.
    var extent: CGFloat
    /// Whether a match is filled in (the person's own) or only outlined (help's).
    var isFilled: Bool
    /// Whether the mark is drawn in the lighter color.
    var isMuted: Bool

    init(isFromHelp: Bool, square: CGSize) {
        let side = min(square.width, square.height)
        lineWidth = max(1, side * (isFromHelp ? 0.045 : 0.07))
        extent = side * (isFromHelp ? 0.34 : 0.48)
        isFilled = !isFromHelp
        isMuted = isFromHelp
    }
}
