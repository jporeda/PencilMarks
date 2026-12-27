// The fonts the grid's names are measured and drawn in, so the room worked
// out for a name is the room it takes.

import SwiftUI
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
        return BoardTextMeasurer(
            lineHeight: (font.lineHeight + max(0, font.leading)).rounded(.up),
            spaceWidth: (" " as NSString).size(withAttributes: attributes).width,
            wordWidth: { ($0 as NSString).size(withAttributes: attributes).width })
    }
}
