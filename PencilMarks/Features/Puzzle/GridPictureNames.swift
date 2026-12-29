// The items' names and icons at one edge of the grid, as they are at one moment.

import SwiftUI

/// One edge's items: the icon next to the squares and the name beyond it, whichever are on.
struct GridPictureNames: View {
    let session: GridPuzzleSession
    let edge: NameLean.Edge
    let icons: PuzzleIcons
    let looks: GridLooks
    let moment: GridMoment
    let touch: BoardTouch

    private var isTop: Bool { edge == .top }
    private func at(_ bands: Bands) -> CGFloat { isTop ? bands.top : bands.side }
    private var square: CGFloat { isTop ? moment.square.width : moment.square.height }
    /// The room for names and icons together.
    private var band: CGFloat { max(0, at(moment.names) + at(moment.icons)) }
    private var radians: CGFloat { at(moment.lean) * .pi / 180 }

    var body: some View {
        let definition = session.definition
        let slid = isTop ? moment.slid.x : moment.slid.y, length = isTop ? moment.view.width : moment.view.height
        let categories = isTop ? definition.columnCategories : definition.rowCategories
        ZStack(alignment: .topLeading) {
            ForEach(Array(categories.enumerated()), id: \.element) { index, category in
                ForEach(0..<definition.itemCount, id: \.self) { item in
                    let start = square * CGFloat(index * definition.itemCount + item) - slid
                    if start > -square, start < length {
                        label(ItemRef(category: category, item: item)).offset(x: isTop ? start : 0, y: isTop ? 0 : start)
                    }
                }
            }
        }
        .frame(width: isTop ? max(0, length) : band, height: isTop ? band : max(0, length), alignment: .topLeading)
        .clipShape(strip)
        .offset(x: isTop ? moment.left : moment.titles.side, y: isTop ? moment.titles.top : moment.head)
    }

    private var strip: NameStrip { NameStrip(edge: edge, slope: tan(radians), straight: at(moment.icons)) }

    private func label(_ item: ItemRef) -> some View {
        let isMentioned = session.highlightedItems.contains(item), pressed = touch.press?.square
        let name = session.definition.name(of: item)
        return ZStack(alignment: isTop ? .bottom : .trailing) {
            if moment.nameShare > 0 {
                words(item, name: name, isMentioned: isMentioned, isPressed: pressed?.a == item || pressed?.b == item).opacity(moment.nameShare)
            }
            if at(moment.iconShares) > 0, let side = looks.now.tile {
                GridTile(name: name, icon: icons.all[item], letters: icons.letters[item], side: side, isOutlined: isMentioned)
                    .equatable()
                    .scaleEffect(moment.tile / side)
                    .opacity(at(moment.iconShares))
                    .frame(width: isTop ? square : max(0, at(moment.icons)), height: isTop ? max(0, at(moment.icons)) : square)
            }
        }
        .frame(width: isTop ? square : band, height: isTop ? band : square, alignment: isTop ? .bottom : .trailing)
        .background { if isMentioned, !isBoardAlone(item.category) { strip.fill(BoardColor.mentioned) } }
    }

    /// The names of one section that don't lean have a tint of their own.
    private func isBoardAlone(_ category: Int) -> Bool {
        guard moment.nameShare > 0, case .board = looks.now.names(edge)[category] else { return false }
        return true
    }

    /// The name in one look, or going from one to the other. Where they break it alike it is one name that turns
    /// and changes its size, and otherwise one fades into the other.
    @ViewBuilder
    private func words(_ item: ItemRef, name: String, isMentioned: Bool, isPressed: Bool) -> some View {
        let pair = looks.pair.map { $0.names(edge)[item.category] }
        let shown = pair[looks.turn]
        let isOne = pair[0] == pair[1] || lines(of: name, pair[0]).map { $0 == lines(of: name, pair[1]) } ?? false
        ForEach(isOne ? [looks.turn] : [0, 1], id: \.self) { index in
            if let look = isOne ? shown : pair[index] {
                word(item, name: name, look: look, isMentioned: isMentioned, isPressed: isPressed)
                    .opacity(isOne ? 1 : pair[1 - index] == nil ? 1 : index == 1 ? moment.turn : 1 - moment.turn)
            }
        }
    }

    /// The lines of a leaning name.
    private func lines(of name: String, _ look: GridLook.Name?) -> [String]? {
        guard case let .leaning(lean, size, most, _) = look else { return nil }
        return BoardTextFitting.lines(of: name, width: lean.length, most: most, text: BoardFonts.measurer(size: size))
    }

    @ViewBuilder
    private func word(_ item: ItemRef, name: String, look: GridLook.Name, isMentioned: Bool, isPressed: Bool) -> some View {
        let isBold = isMentioned || isPressed
        switch look {
        case let .leaning(lean, size, _, least):
            let lines = lines(of: name, look) ?? [], scale = at(moment.letters) / size
            ZStack {
                ForEach(lines.indices, id: \.self) { index in
                    GridWord(words: lines[index], letters: size, length: lean.length, isBold: isBold, isPressed: isPressed,
                             leastScale: name.count > 20 ? least : 1)
                        .equatable()
                        .scaleEffect(scale, anchor: .trailing)
                        .rotationEffect(.degrees(isTop ? 90 - at(moment.lean) : at(moment.lean)), anchor: .trailing)
                        .offset(end(lean, line: index, of: lines.count, scale: scale, length: lean.length))
                }
            }
            .frame(width: isTop ? square : 0, height: isTop ? 0 : square)
        case let .level(size, letters, lines):
            GridLevelName(name: name, letters: letters, width: size.width, height: size.height, lines: lines, isBold: isBold, isPressed: isPressed)
                .equatable()
                .frame(width: 0, alignment: .trailing)
                .offset(x: -moment.icons.side)
        case let .board(style):
            BoardName(text: name, icon: style.hasIcon ? icons.own[item] : nil, style: style,
                      isMentioned: isMentioned, isPressed: isPressed)
                .equatable()
                .frame(width: isTop ? square : 0, height: isTop ? 0 : square, alignment: isTop ? .bottom : .trailing)
        }
    }

    /// From the middle of a line's frame to where that has to be for the line to end at its place by the squares.
    private func end(_ lean: NameLean, line: Int, of lines: Int, scale: CGFloat, length: CGFloat) -> CGSize {
        let up = at(moment.end)
        let aside = ((CGFloat(lines - 1) / 2 - CGFloat(line)) * lean.line + lean.lift) * scale / cos(radians)
        let out = up + at(moment.icons)
        return isTop ? CGSize(width: aside - up * tan(radians) - length / 2, height: -out)
            : CGSize(width: -out - length / 2, height: -aside - up * tan(radians))
    }
}

/// One line of a leaning name, drawn once and only turned and moved while the grid moves.
private struct GridWord: View, Equatable {
    let words: String
    let letters: CGFloat
    let length: CGFloat
    let isBold: Bool
    let isPressed: Bool
    let leastScale: CGFloat

    var body: some View {
        Text(words)
            .font(BoardFonts.font(size: letters, isBold: isBold))
            .lineLimit(1)
            .minimumScaleFactor(leastScale)
            .frame(width: length, height: BoardFonts.measurer(size: letters).lineHeight, alignment: .trailing)
            .foregroundStyle(isPressed ? BoardColor.blue : .primary)
    }
}

/// A level name beside the rows of the whole grid.
private struct GridLevelName: View, Equatable {
    let name: String
    let letters: CGFloat
    let width: CGFloat
    let height: CGFloat
    let lines: Int
    let isBold: Bool
    let isPressed: Bool

    var body: some View {
        let words = BoardTextFitting.lines(of: name, width: width - LabeledGridLayout.aroundNames, most: lines, text: BoardFonts.measurer(size: letters))
        Text(words.joined(separator: "\n"))
            .font(BoardFonts.font(size: letters, isBold: isBold))
            .lineLimit(lines)
            .multilineTextAlignment(.trailing)
            .minimumScaleFactor(name.count > 20 ? 0.5 : 1)
            .padding(.horizontal, 4)
            .frame(width: width, height: height, alignment: .trailing)
            .foregroundStyle(isPressed ? BoardColor.blue : .primary)
    }
}

/// An item's icon, or two letters where another looks the same.
private struct GridTile: View, Equatable {
    let name: String
    let icon: ItemIcon?
    let letters: String?
    let side: CGFloat
    let isOutlined: Bool

    var body: some View {
        ItemIconTile(icon: icon ?? .suggested(for: name), name: name, letters: letters,
                     fontSize: side * (side < 18 ? 0.7 : 0.65), side: side, corner: side / 4)
            .overlay { if isOutlined { RoundedRectangle(cornerRadius: side / 4).stroke(PageColor.readingEdge, lineWidth: 2) } }
    }
}
