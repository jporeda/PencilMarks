// The names around the board: item names down the left and (turned to
// read upwards) across the top, the category names in their bands, and
// the rules drawn through them.

import SwiftUI

/// One part of the item names around a board (see `BoardNamePart`) with
/// the rules drawn through it, each name in the frame the geometry gives
/// it. Category names in their bands are drawn by `BoardHeaderNames`.
/// The view is the size of the whole board, so it lines up with the
/// squares when placed at the board's corner. Depends only on the
/// puzzle's shape and the layout, never on the marks or on scrolling, so
/// neither redraws it.
struct BoardNameBand: View, Equatable {
    let definition: GridDefinition
    let geometry: BoardGeometry
    let fonts: BoardFonts
    let part: BoardNamePart

    /// Extra canvas around the board so thick rules on its outer edges
    /// are drawn at full width.
    private static let bleed = BoardPainter.thickRule

    var body: some View {
        let nameFont = geometry.labelUnit == .item ? fonts.labelFont : fonts.headerFont
        ZStack(alignment: .topLeading) {
            Canvas { context, _ in
                context.translateBy(x: Self.bleed, y: Self.bleed)
                BoardPainter.drawNameRules(geometry, part: part, in: &context)
            }
            .frame(width: geometry.contentSize.width + Self.bleed * 2,
                   height: geometry.contentSize.height + Self.bleed * 2)
            .padding(-Self.bleed)
            switch part {
            case .side:
                ForEach(geometry.sideLabels) { label in
                    BoardName(text: name(of: label), frame: label.frame, isTurned: false, alignment: .trailing)
                        .font(nameFont)
                }
            case .top:
                ForEach(geometry.topLabels) { label in
                    BoardName(text: name(of: label), frame: label.frame, isTurned: true, alignment: .leading)
                        .font(nameFont)
                }
            case .corner:
                EmptyView()
            }
        }
        .frame(width: geometry.contentSize.width, height: geometry.contentSize.height, alignment: .topLeading)
    }

    /// The text of a label: an item's name, or its category's name.
    private func name(of label: BoardLabel) -> String {
        guard definition.categories.indices.contains(label.category) else { return "" }
        guard let item = label.item else { return definition.categories[label.category].name }
        return definition.name(of: ItemRef(category: label.category, item: item))
    }
}

/// The category names of one band of headers, each in the frame it is
/// given. The frames follow the scrolling (see `BoardPinning.heldHeaders`),
/// so this is redrawn as the board scrolls; it holds only a few names.
struct BoardHeaderNames: View {
    let definition: GridDefinition
    let headers: [BoardLabel]
    /// True for the names at the left, which read upwards.
    let isTurned: Bool
    let font: Font
    /// The size of the whole board, whose corner the frames are measured from.
    let boardSize: CGSize

    var body: some View {
        ZStack(alignment: .topLeading) {
            ForEach(headers) { label in
                BoardName(text: definition.categories.indices.contains(label.category)
                              ? definition.categories[label.category].name : "",
                          frame: label.frame, isTurned: isTurned, alignment: .center)
                    .font(font)
            }
        }
        .frame(width: boardSize.width, height: boardSize.height, alignment: .topLeading)
    }
}

/// One name in its frame, wrapping as needed and never cut short. When
/// turned, the text reads upwards and starts at the bottom of the frame.
struct BoardName: View {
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
