// The names around the board: item names down the left and (turned to
// read upwards) across the top, and the category names in their bands.

import SwiftUI

/// Every name around a board, each in the frame the geometry gives it.
/// Depends only on the puzzle's shape and the layout, never on the marks,
/// so marking a square does not redraw it.
struct BoardLabelsLayer: View, Equatable {
    let definition: GridDefinition
    let geometry: BoardGeometry
    let fonts: BoardFonts

    var body: some View {
        let nameFont = geometry.labelUnit == .item ? fonts.labelFont : fonts.headerFont
        ZStack(alignment: .topLeading) {
            ForEach(geometry.sideLabels) { label in
                BoardName(text: name(of: label), frame: label.frame, isTurned: false, alignment: .trailing)
                    .font(nameFont)
            }
            ForEach(geometry.topLabels) { label in
                BoardName(text: name(of: label), frame: label.frame, isTurned: true, alignment: .leading)
                    .font(nameFont)
            }
            ForEach(geometry.sideHeaders) { label in
                BoardName(text: name(of: label), frame: label.frame, isTurned: true, alignment: .center)
                    .font(fonts.headerFont)
            }
            ForEach(geometry.topHeaders) { label in
                BoardName(text: name(of: label), frame: label.frame, isTurned: false, alignment: .center)
                    .font(fonts.headerFont)
            }
        }
        .frame(width: geometry.contentSize.width, height: geometry.contentSize.height, alignment: .topLeading)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    /// The text of a label: an item's name, or its category's name.
    private func name(of label: BoardLabel) -> String {
        guard definition.categories.indices.contains(label.category) else { return "" }
        guard let item = label.item else { return definition.categories[label.category].name }
        return definition.name(of: ItemRef(category: label.category, item: item))
    }
}

/// One name in its frame, wrapping as needed and never cut short. When
/// turned, the text reads upwards and starts at the bottom of the frame.
private struct BoardName: View {
    let text: String
    let frame: CGRect
    let isTurned: Bool
    let alignment: Alignment

    /// Clear space kept at each end of the text.
    private static let margin: CGFloat = 3

    var body: some View {
        let length = (isTurned ? frame.height : frame.width) - Self.margin * 2
        let thickness = isTurned ? frame.width : frame.height
        Text(text)
            .multilineTextAlignment(textAlignment)
            .lineLimit(nil)
            .minimumScaleFactor(0.8)
            .frame(width: max(0, length), height: thickness, alignment: alignment)
            .rotationEffect(.degrees(isTurned ? -90 : 0))
            .frame(width: frame.width, height: frame.height)
            .position(x: frame.midX, y: frame.midY)
    }

    private var textAlignment: TextAlignment {
        switch alignment {
        case .trailing: .trailing
        case .center: .center
        default: .leading
        }
    }
}
