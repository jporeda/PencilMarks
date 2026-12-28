// How high the clue box is: as high as the puzzle's largest clue needs, up to
// the chosen number of lines, so it keeps its height from one clue to the next.

import UIKit

/// The height that shows a clue with everything in the box. Lines past the limit scroll.
struct ClueBoxHeight: Equatable {
    /// One clue as the box shows it.
    struct Content: Equatable {
        /// Such as "3/15".
        let place: String
        let text: String
        let note: String
        /// The words of its pair buttons; empty when it is about one section.
        let pairs: [String]
    }

    let contents: [Content]
    /// The width of the box.
    let width: CGFloat
    let category: UIContentSizeCategory
    /// The most lines of a clue; nil for all of them.
    var lines: Int?

    /// The height of the largest clue.
    var largest: CGFloat {
        let traits = UITraitCollection(preferredContentSizeCategory: category)
        let body = UIFont.preferredFont(forTextStyle: .body, compatibleWith: traits)
        let bold = UIFont(descriptor: body.fontDescriptor.withSymbolicTraits(.traitBold) ?? body.fontDescriptor, size: body.pointSize)
        let small = UIFont.preferredFont(forTextStyle: .subheadline, compatibleWith: traits)
        let scale = UIFontMetrics(forTextStyle: .body).scaledValue(for: 17, compatibleWith: traits) / 17
        return contents.map { height(of: $0, body: body, bold: bold, small: small, scale: scale) }.max() ?? 0
    }

    private func height(of content: Content, body: UIFont, bold: UIFont, small: UIFont, scale: CGFloat) -> CGFloat {
        let room = width - ClueBoxMetrics.circle - ClueBoxMetrics.trailing
        let words = NSMutableAttributedString(string: content.place, attributes: [.font: bold])
        words.append(NSAttributedString(string: "  " + content.text, attributes: [.font: body]))
        var height = Self.height(of: words, width: room)
        if !content.note.isEmpty {
            // Its symbol is as wide as two letters, with a space after it.
            let note = NSAttributedString(string: content.note, attributes: [.font: small])
            height += 4 + Self.height(of: note, width: room - small.pointSize * 2)
        }
        // The words end with a point to scroll to.
        if let lines { height = min(height, (CGFloat(lines) * body.lineHeight).rounded(.up)) }
        height = max(ClueBoxMetrics.button, height + ClueBoxMetrics.aroundWords + ClueBoxMetrics.underWords) + 1
        // SwiftUI can set lines a little higher than they measure.
        height += 2
        if !content.pairs.isEmpty {
            let pairs = CluePairButtons.Arrangement(titles: content.pairs, width: width - ClueBoxMetrics.aroundPairs * 2, textScale: scale)
            // Two lines of words at the least, which is when the buttons stay under them.
            height = max(height, ClueBoxMetrics.least(line: BoardFonts.measurer(size: 17 * scale).lineHeight) - ClueBoxMetrics.button)
                + pairs.height + ClueBoxMetrics.underPairs
        }
        return (height + ClueBoxMetrics.button).rounded(.up)
    }

    private static func height(of text: NSAttributedString, width: CGFloat) -> CGFloat {
        text.boundingRect(with: CGSize(width: width, height: .greatestFiniteMagnitude),
                          options: [.usesLineFragmentOrigin, .usesFontLeading], context: nil).height.rounded(.up)
    }
}
