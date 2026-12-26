// The fonts the board's names are both measured and drawn in, so the
// room worked out for a name is the room it really takes.

import SwiftUI
import UIKit

/// The two fonts of the board at one text size: one for item names and
/// one (heavier) for category names. Layout measures with the same
/// `UIFont` values that the labels are drawn with.
struct BoardFonts: Equatable {
    /// Item names.
    let label: UIFont
    /// Category names.
    let header: UIFont

    /// Fonts for a Dynamic Type size. Narrow screens use a slightly
    /// smaller style so eight columns and their names fit side by side.
    init(dynamicTypeSize: DynamicTypeSize, isCompact: Bool) {
        let traits = UITraitCollection(preferredContentSizeCategory: UIContentSizeCategory(dynamicTypeSize))
        label = UIFont.preferredFont(forTextStyle: isCompact ? .caption1 : .footnote, compatibleWith: traits)
        header = UIFont.systemFont(ofSize: label.pointSize, weight: .semibold)
    }

    var labelFont: Font { Font(label as CTFont) }
    var headerFont: Font { Font(header as CTFont) }

    var labelMeasurer: BoardTextMeasurer { Self.measurer(for: label) }
    var headerMeasurer: BoardTextMeasurer { Self.measurer(for: header) }

    /// Measurements of a font for `BoardTextFitting`.
    static func measurer(for font: UIFont) -> BoardTextMeasurer {
        let attributes: [NSAttributedString.Key: Any] = [.font: font]
        return BoardTextMeasurer(
            lineHeight: (font.lineHeight + max(0, font.leading)).rounded(.up),
            spaceWidth: (" " as NSString).size(withAttributes: attributes).width,
            wordWidth: { ($0 as NSString).size(withAttributes: attributes).width })
    }
}
