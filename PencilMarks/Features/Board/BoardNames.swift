// The names down the side and across the top of the grid. Each is a button
// that lists the clues about it.

import SwiftUI

/// What the names need to be drawn, apart from the finger on the grid.
struct BoardNamesContent: Equatable {
    var definition: GridDefinition
    var layout: BoardLayout
    var icons: [ItemRef: ItemIcon]
    /// Two letters in place of an icon that another name has too.
    var letters: [ItemRef: String] = [:]
    /// The names in the clue being read, which are yellow.
    var mentioned: Set<ItemRef>
}

/// The names of one category, down the side or across the top.
struct BoardNames: View {
    enum Edge { case side, top }

    let content: BoardNamesContent
    let edge: Edge
    let touch: BoardTouch
    let onChoose: (ItemRef) -> Void

    var body: some View {
        let layout = content.layout
        let pressed = touch.press?.square
        let categories = edge == .side ? layout.geometry.rows : layout.geometry.columns
        let stack = edge == .side ? AnyLayout(VStackLayout(spacing: 0)) : AnyLayout(HStackLayout(spacing: 0))
        stack {
            ForEach(categories, id: \.self) { category in
                ForEach(0..<layout.geometry.itemCount, id: \.self) { item in
                    let ref = ItemRef(category: category, item: item)
                    BoardName(text: content.definition.name(of: ref),
                              icon: layout.showsIcons ? content.icons[ref] : nil,
                              letters: layout.showsOnlyIcons ? content.letters[ref] : nil,
                              style: style(of: category), isMentioned: content.mentioned.contains(ref),
                              isPressed: pressed?.a == ref || pressed?.b == ref,
                              onChoose: { onChoose(ref) })
                        .equatable()
                }
            }
        }
    }

    private func style(of category: Int) -> BoardName.Style {
        let layout = content.layout
        if layout.showsOnlyIcons {
            let square = layout.geometry.square
            return .init(shape: edge == .side ? .sideIcon : .topIcon,
                         size: edge == .side ? CGSize(width: layout.sideWidth, height: square.height)
                             : CGSize(width: square.width, height: layout.headHeight), fontSize: layout.fonts.side, iconSize: layout.largeIcon)
        }
        switch edge {
        case .side:
            return .init(shape: .side, size: CGSize(width: layout.sideWidth, height: layout.geometry.square.height),
                         fontSize: layout.fonts.side)
        case .top:
            return .init(shape: layout.turned.contains(category) ? .turned : .level,
                         size: CGSize(width: layout.geometry.square.width, height: layout.headHeight),
                         fontSize: layout.fonts.head)
        }
    }
}

/// One name beside the squares, in the room the layout gives it and never cut short.
struct BoardName: View, Equatable {
    struct Style: Equatable {
        enum Shape { case side, level, turned, sideIcon, topIcon }
        var shape: Shape
        var size: CGSize
        var fontSize: CGFloat
        /// The size of an icon that stands in for the name.
        var iconSize: CGFloat = 0
    }

    let text: String
    let icon: ItemIcon?
    let letters: String?
    let style: Style
    let isMentioned: Bool
    let isPressed: Bool
    let onChoose: () -> Void

    nonisolated static func == (lhs: Self, rhs: Self) -> Bool {
        lhs.text == rhs.text && lhs.icon == rhs.icon && lhs.letters == rhs.letters && lhs.style == rhs.style
            && lhs.isMentioned == rhs.isMentioned && lhs.isPressed == rhs.isPressed
    }

    var body: some View {
        Button(action: onChoose) {
            words
                .frame(width: style.size.width, height: style.size.height, alignment: alignment)
                .background(isMentioned ? BoardColor.mentioned : .clear, in: background)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(text)
        .accessibilityValue(isMentioned ? "in the clue you're reading" : "")
        .accessibilityHint("Shows it with the others of its category")
    }

    private var name: some View {
        Text(text)
            .font(BoardFonts.font(size: style.fontSize, isBold: isMentioned || isPressed))
            .foregroundStyle(isPressed ? BoardColor.blue : .primary)
            // A name of over 20 characters may need to be a little smaller.
            .minimumScaleFactor(0.6)
    }

    @ViewBuilder
    private var words: some View {
        switch style.shape {
        case .sideIcon, .topIcon:
            ItemIconTile(icon: icon ?? .suggested(for: text), name: text, letters: letters, fontSize: style.iconSize * 0.63,
                         side: style.iconSize, corner: 8)
                .overlay { if isMentioned || isPressed { RoundedRectangle(cornerRadius: 8).stroke(isPressed ? BoardColor.blue : PageColor.readingEdge, lineWidth: 2) } }
        case .side:
            HStack(spacing: BoardLayout.sidePadding.afterIcon) {
                if let icon { BoardIcon(icon: icon, name: text) }
                name.multilineTextAlignment(.leading)
            }
            .padding(.leading, icon == nil ? BoardLayout.slimBefore : BoardLayout.sidePadding.before)
            .padding(.trailing, BoardLayout.sidePadding.after - 1)
        case .level:
            VStack(spacing: 2) {
                if let icon { BoardIcon(icon: icon, name: text) }
                name.lineLimit(1)
            }
            .padding(.bottom, 3)
        case .turned:
            name.multilineTextAlignment(.leading)
                .frame(width: style.size.height - BoardLayout.turnedPadding, height: style.size.width, alignment: .leading)
                .rotationEffect(.degrees(-90))
                .frame(width: style.size.width, height: style.size.height)
        }
    }

    private var alignment: Alignment {
        switch style.shape {
        case .side: .leading
        case .level: .bottom
        case .turned, .sideIcon, .topIcon: .center
        }
    }

    private var background: UnevenRoundedRectangle {
        style.shape == .side || style.shape == .sideIcon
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

/// The category names over and beside the names of the whole grid.
struct BoardCategoryNames: View {
    let content: BoardNamesContent
    let edge: BoardNames.Edge

    var body: some View {
        let layout = content.layout
        let square = layout.geometry.square
        let count = CGFloat(layout.geometry.itemCount)
        let stack = edge == .side ? AnyLayout(VStackLayout(spacing: 0)) : AnyLayout(HStackLayout(spacing: 0))
        stack {
            ForEach(edge == .side ? layout.geometry.rows : layout.geometry.columns, id: \.self) { category in
                let length = count * (edge == .side ? square.height : square.width)
                let thickness = edge == .side ? layout.sideTitleWidth : layout.headTitleHeight
                Text(content.definition.categories[category].name)
                    .font(BoardFonts.font(size: layout.fonts.head, isBold: true))
                    .lineLimit(1)
                    .minimumScaleFactor(0.5)
                    .frame(width: length - 4, height: thickness)
                    .rotationEffect(.degrees(edge == .side ? -90 : 0))
                    .frame(width: edge == .side ? thickness : length, height: edge == .side ? length : thickness)
            }
        }
        .accessibilityHidden(true)
    }
}
