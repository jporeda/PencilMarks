// The fonts the grid's names are measured and drawn in, so the room worked
// out for a name is the room it takes.

import SwiftUI
import Synchronization
import UIKit

/// The sizes of the names beside the squares, down the side and across the top.
struct BoardFonts: Equatable {
    var side: CGFloat
    var head: CGFloat

    /// The largest a name beside the squares grows to.
    static let largest: CGFloat = 22

    /// The font a name is drawn in. A name in the clue being read is heavier.
    static func font(size: CGFloat, isBold: Bool) -> Font {
        Font(uiFont(size: size, isBold: isBold) as CTFont)
    }

    private static func uiFont(size: CGFloat, isBold: Bool) -> UIFont {
        .systemFont(ofSize: size, weight: isBold ? .bold : .regular)
    }

    /// Measures names in the heavier weight, so a name keeps its place and
    /// its lines when it turns bold.
    static func measurer(size: CGFloat) -> BoardTextMeasurer {
        measurer(for: uiFont(size: size, isBold: true))
    }

    /// Measurements of a font for `BoardTextFitting`.
    static func measurer(for font: UIFont) -> BoardTextMeasurer {
        let attributes: [NSAttributedString.Key: Any] = [.font: font]
        let widths = WordWidths.of(font)
        func width(_ word: String) -> CGFloat { widths.width(of: word) { ($0 as NSString).size(withAttributes: attributes).width } }
        return BoardTextMeasurer(lineHeight: (font.lineHeight + max(0, font.leading)).rounded(.up), spaceWidth: width(" "), wordWidth: width)
    }
}

/// The widths of words in one font, kept once measured. Choosing the sizes of a grid asks for the same few
/// words many hundreds of times, and measuring them is nearly all of that work.
private final class WordWidths: Sendable {
    private let known = Mutex<[String: CGFloat]>([:])
    private static let fonts = Mutex<[UIFont: WordWidths]>([:])
    /// Far more than the names of one puzzle. Past it everything is measured again.
    private static let most = 2000

    static func of(_ font: UIFont) -> WordWidths {
        fonts.withLock { fonts in
            if let widths = fonts[font] { return widths }
            let widths = WordWidths()
            fonts[font] = widths
            return widths
        }
    }

    func width(of word: String, measured: (String) -> CGFloat) -> CGFloat {
        if let width = known.withLock({ $0[word] }) { return width }
        let width = measured(word)
        known.withLock { known in
            if known.count >= Self.most { known.removeAll() }
            known[word] = width
        }
        return width
    }
}
