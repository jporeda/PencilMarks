// The names down the side and across the top of the grid: the buttons that open their categories, and how one
// section draws a name that doesn't lean.

import SwiftUI

/// The names at one edge as buttons, moved along with the squares but never off their edge. They only take taps
/// and speak to VoiceOver: the names are drawn in the grid's picture.
struct GridNameButtons: View {
    let session: GridPuzzleSession
    let edge: NameLean.Edge
    let categories: [Int]
    /// The length of a square along the edge, and how much of the edge is in view.
    let square: CGFloat
    let length: CGFloat
    /// The room for the names, and what each takes taps in.
    let band: CGFloat
    let strip: NameStrip
    let scroll: BoardScrollState
    /// Called with a name the person tapped.
    let onName: (ItemRef) -> Void
    @Environment(\.areControlsOff) private var isOff

    var body: some View {
        let isTop = edge == .top, slid = isTop ? scroll.offset.x : scroll.offset.y, count = session.definition.itemCount
        ZStack(alignment: .topLeading) {
            ForEach(Array(categories.enumerated()), id: \.element) { index, category in
                ForEach(0..<count, id: \.self) { item in
                    let start = square * CGFloat(index * count + item) - slid
                    if start > -square, start < length {
                        button(ItemRef(category: category, item: item)).offset(x: isTop ? start : 0, y: isTop ? 0 : start)
                    }
                }
            }
        }
        .frame(width: isTop ? length : band, height: isTop ? band : length, alignment: .topLeading)
        .contentShape(strip)
    }

    private func button(_ item: ItemRef) -> some View {
        Button { onName(item) } label: {
            Color.clear.frame(width: edge == .top ? square : band, height: edge == .top ? band : square)
        }
        .buttonStyle(NameButtonStyle(strip: strip))
        .disabled(isOff)
        .accessibilityLabel(session.definition.name(of: item))
        .accessibilityValue(session.highlightedItems.contains(item) ? "in the clue you're reading" : "")
        .accessibilityHint("Shows it with the others of its category")
        .accessibilityHidden(isOff)
    }
}

/// Tints a name's strip while it is pressed, and takes taps in all of it.
private struct NameButtonStyle: ButtonStyle {
    let strip: NameStrip

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .background { strip.fill(PageColor.link.opacity(configuration.isPressed ? 0.25 : 0)) }
            .contentShape([.interaction, .accessibility], strip)
    }
}

/// One name beside one section's squares that doesn't lean, in the room the layout gives it and never cut short. Drawn only.
struct BoardName: View, Equatable {
    struct Style: Equatable {
        enum Shape { case side, level }
        var shape: Shape
        var size: CGSize
        var fontSize: CGFloat
        /// Whether an icon stands beside the words.
        var hasIcon = false
    }

    let text: String
    let icon: ItemIcon?
    let style: Style
    let isMentioned: Bool
    let isPressed: Bool

    var body: some View {
        words
            .frame(width: style.size.width, height: style.size.height, alignment: alignment)
            .background { background.fill(isMentioned ? BoardColor.mentioned : .clear) }
    }

    /// The name broken where its lines are most alike in length.
    private var sideWords: String {
        let padding = BoardLayout.sidePadding
        let around = padding.after + (icon == nil ? BoardLayout.slimBefore : padding.before + BoardLayout.iconSize + padding.afterIcon)
        return BoardTextFitting.lines(of: text, width: style.size.width - around, most: .max, text: BoardFonts.measurer(size: style.fontSize))
            .joined(separator: "\n")
    }

    private func name(_ words: String) -> some View {
        Text(words)
            .font(BoardFonts.font(size: style.fontSize, isBold: isMentioned || isPressed))
            .foregroundStyle(isPressed ? BoardColor.blue : .primary)
            // A name of over 20 characters may need to be a little smaller.
            .minimumScaleFactor(0.6)
    }

    @ViewBuilder
    private var words: some View {
        switch style.shape {
        case .side:
            HStack(spacing: BoardLayout.sidePadding.afterIcon) {
                if let icon { BoardIcon(icon: icon, name: text) }
                name(sideWords).multilineTextAlignment(.leading)
            }
            .padding(.leading, icon == nil ? BoardLayout.slimBefore : BoardLayout.sidePadding.before)
            .padding(.trailing, BoardLayout.sidePadding.after - 1)
        case .level:
            VStack(spacing: 2) {
                if let icon { BoardIcon(icon: icon, name: text) }
                name(text).lineLimit(1)
            }
            .padding(.bottom, 3)
        }
    }

    private var alignment: Alignment {
        switch style.shape {
        case .side: .leading
        case .level: .bottom
        }
    }

    private var background: UnevenRoundedRectangle {
        style.shape == .side
            ? UnevenRoundedRectangle(topLeadingRadius: 8, bottomLeadingRadius: 8)
            : UnevenRoundedRectangle(topLeadingRadius: 8, topTrailingRadius: 8)
    }
}

/// A name's icon, small enough to stand beside it. Decoration only.
struct BoardIcon: View {
    let icon: ItemIcon
    let name: String

    var body: some View {
        ItemIconTile(icon: icon, name: name, fontSize: 12, side: BoardLayout.iconSize, corner: 5)
            .accessibilityHidden(true)
    }
}

extension BoardLayout {
    /// How this layout draws a name that doesn't lean.
    func style(_ edge: NameLean.Edge) -> BoardName.Style {
        let isSide = edge == .side, square = geometry.square
        let size = isSide ? CGSize(width: sideWidth, height: square.height) : CGSize(width: square.width, height: headHeight)
        return .init(shape: isSide ? .side : .level, size: size, fontSize: isSide ? fonts.side : fonts.head, hasIcon: showsIcons)
    }
}
