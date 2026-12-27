// The puzzle's name in the title bar.

import SwiftUI

/// The puzzle's name beside Back, on up to two lines and never cut short.
struct PuzzleTitle: View {
    let title: String
    /// The width of the whole screen.
    let screenWidth: CGFloat
    /// The accessibility text sizes. Passed in, as a title bar holds its own text size down.
    let isLargestText: Bool

    /// What Back, Help and "..." and the gaps between them take of the bar.
    private static let buttons: CGFloat = 256

    var body: some View {
        let width = max(120, screenWidth - Self.buttons)
        let size = Self.fontSize(for: title, width: width, isLargestText: isLargestText)
        Text(title)
            .font(.system(size: size, weight: .bold))
            .lineLimit(2)
            .minimumScaleFactor(0.6)
            .multilineTextAlignment(.leading)
            .frame(width: width, alignment: .leading)
            .accessibilityAddTraits(.isHeader)
            .accessibilityShowsLargeContentViewer { Text(title) }
    }

    /// The largest size that shows the name on one line, or a smaller one
    /// that shows it on two without breaking a word.
    static func fontSize(for title: String, width: CGFloat, isLargestText: Bool) -> CGFloat {
        func lines(_ size: CGFloat) -> Int {
            let text = BoardFonts.measurer(size: size)
            let widest = BoardTextFitting.words(of: title).map(text.wordWidth).max() ?? 0
            return widest > width ? .max : BoardTextFitting.lineCount(of: title, width: width, text: text)
        }
        if isLargestText, let size = [28, 22].first(where: { lines($0) == 1 }) { return size }
        // Two larger lines are higher than the bar.
        let sizes: [CGFloat] = isLargestText ? [18, 17, 15, 13] : [17, 15, 13]
        return sizes.first { lines($0) <= 2 } ?? 13
    }
}
