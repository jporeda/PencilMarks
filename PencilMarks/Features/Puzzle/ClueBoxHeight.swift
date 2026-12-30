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

        init(place: String, text: String, note: String) {
            self.place = place
            self.text = text
            self.note = note
        }

        init(_ clue: Clue, number: Int, count: Int) {
            self.init(place: "\(number)/\(count)", text: clue.shownText, note: clue.note)
        }
    }

    let contents: [Content]
    /// The width of the box.
    let width: CGFloat
    let category: UIContentSizeCategory
    /// The most lines of a clue; nil for all of them.
    var lines: Int?

    /// The height of the largest clue.
    var largest: CGFloat {
        let words = contents.map { Self.wordsHeight(of: $0, width: width, category: category, lines: lines) }.max()
        // SwiftUI can set lines a little higher than they measure.
        return words.map { ($0 + 2 + ClueBoxMetrics.button).rounded(.up) } ?? 0
    }

    /// The height of the part over the buttons that shows a clue's words and note, up to `lines` of them.
    static func wordsHeight(of content: Content, width: CGFloat, category: UIContentSizeCategory, lines: Int? = nil) -> CGFloat {
        let traits = UITraitCollection(preferredContentSizeCategory: category)
        let body = UIFont.preferredFont(forTextStyle: .body, compatibleWith: traits)
        let bold = UIFont(descriptor: body.fontDescriptor.withSymbolicTraits(.traitBold) ?? body.fontDescriptor, size: body.pointSize)
        let room = width - ClueBoxMetrics.beside * 2
        let words = NSMutableAttributedString(string: content.place, attributes: [.font: bold])
        words.append(NSAttributedString(string: "  " + content.text, attributes: [.font: body]))
        var height = height(of: words, width: room)
        if !content.note.isEmpty {
            let small = UIFont.preferredFont(forTextStyle: .subheadline, compatibleWith: traits)
            // Its symbol is as wide as two letters, with a space after it.
            height += 4 + Self.height(of: NSAttributedString(string: content.note, attributes: [.font: small]), width: room - small.pointSize * 2)
        }
        if let lines { height = min(height, (CGFloat(lines) * body.lineHeight).rounded(.up)) }
        // The words end with a point to scroll to.
        return max(ClueBoxMetrics.button, height + ClueBoxMetrics.aroundWords + ClueBoxMetrics.underWords) + 1
    }

    private static func height(of text: NSAttributedString, width: CGFloat) -> CGFloat {
        text.boundingRect(with: CGSize(width: width, height: .greatestFiniteMagnitude),
                          options: [.usesLineFragmentOrigin, .usesFontLeading], context: nil).height.rounded(.up)
    }
}
