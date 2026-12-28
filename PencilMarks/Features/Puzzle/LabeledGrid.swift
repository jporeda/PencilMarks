// The whole grid, played like one section. Its titles and names stay in
// place while the squares slide under them.

import SwiftUI

/// Every section, marked the same way as one. It slides only when it is
/// larger than its room. The open section has a blue outline.
struct LabeledGrid: View {
    let session: GridPuzzleSession
    let labels: WholeGridLabels
    let icons: [ItemRef: ItemIcon]
    /// Drawn in place of icons that look like another's.
    let letters: [ItemRef: String]
    let layout: LabeledGridLayout
    /// The most room there is.
    let room: CGSize
    let touch: BoardTouch
    /// Called with a name the person tapped.
    let onName: (ItemRef) -> Void

    @State private var scroll = BoardScrollState()
    @State private var position = ScrollPosition()
    /// The open section is about to change because of a tap in it, which must not move the squares.
    @State private var isFollowingTap = false
    @Environment(\.accessibilityReduceMotion) private var reducesMotion

    /// The room for the squares.
    private var view: CGSize { layout.view(in: room) }

    private var axes: Axis.Set {
        var axes: Axis.Set = []
        if layout.squares.width > view.width { axes.insert(.horizontal) }
        if layout.squares.height > view.height { axes.insert(.vertical) }
        return axes
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            band(.top).padding(.leading, layout.left)
            HStack(alignment: .top, spacing: 0) {
                band(.side)
                squares
            }
        }
        .onAppear { reveal(isAnimated: false) }
        .onChange(of: session.place.square) { _, square in follow(square) }
        .onChange(of: session.place.section) {
            if !isFollowingTap { reveal(isAnimated: !reducesMotion) }
            isFollowingTap = false
        }
        .onChange(of: layout) { reveal(isAnimated: false) }
    }

    private func band(_ edge: BoardNames.Edge) -> some View {
        LabeledGridBand(session: session, edge: edge, labels: labels, icons: icons, letters: letters, layout: layout,
                        length: edge == .top ? view.width : view.height, scroll: scroll, touch: touch, onName: onName)
    }

    // MARK: Squares

    @ViewBuilder
    private var squares: some View {
        let axes = axes
        let geometry = layout.geometry(of: session.definition)
        let content = BoardSquares(session: session, geometry: geometry, touch: touch, scrolling: axes)
            .overlay(alignment: .topLeading) {
                if let frame = geometry.frame(of: session.place.section) {
                    Rectangle().stroke(PageColor.link, lineWidth: 3)
                        .frame(width: frame.width, height: frame.height)
                        .offset(x: frame.minX, y: frame.minY)
                        .allowsHitTesting(false)
                        .accessibilityHidden(true)
                }
            }
        if axes.isEmpty {
            content
        } else {
            ScrollView(axes) {
                content.overlay(alignment: .topLeading) {
                    StaircaseCornerMap(session: session, layout: layout, view: view, scroll: scroll)
                }
            }
            .scrollPosition($position)
            .scrollTargetBehavior(StaysOnSections(layout: layout, view: view))
            .scrollBounceBehavior(.basedOnSize, axes: [.horizontal, .vertical])
            .scrollIndicatorsFlash(onAppear: true)
            .scrollIndicatorsFlash(trigger: labels)
            .onScrollGeometryChange(for: CGPoint.self) { $0.contentOffset } action: { _, offset in
                scroll.offset = offset
            }
            .frame(width: view.width, height: view.height)
        }
    }

    /// Makes the section of the square last marked the open one, so Zoom goes to it.
    private func follow(_ square: CellAddress?) {
        guard let square, let section = session.definition.section(of: square) else { return }
        if section != session.place.section {
            isFollowingTap = true
            session.open(section)
        }
        let geometry = layout.geometry(of: session.definition)
        guard let hit = geometry.hit(for: square) else { return }
        slide(to: geometry.offset(revealing: hit, in: view, from: scroll.offset), isAnimated: !reducesMotion)
    }

    /// Slides so that the open section is in view.
    private func reveal(isAnimated: Bool) {
        guard let frame = layout.geometry(of: session.definition).frame(of: session.place.section) else { return }
        slide(to: LabeledGridLayout.offset(revealing: frame, in: view, of: layout.squares, from: scroll.offset),
              isAnimated: isAnimated)
    }

    private func slide(to target: CGPoint, isAnimated: Bool) {
        guard !axes.isEmpty else {
            scroll.offset = .zero
            return
        }
        let target = layout.wholeSquares(target)
        guard target != scroll.offset else { return }
        withAnimation(isAnimated ? .default : nil) { position.scrollTo(point: target) }
    }
}

/// Ends a slide where there are sections, with little of the staircase's empty corner in view.
private struct StaysOnSections: ScrollTargetBehavior {
    let layout: LabeledGridLayout
    let view: CGSize

    func updateTarget(_ target: inout ScrollTarget, context: TargetContext) {
        target.rect.origin = layout.wholeSquares(layout.offsetOnSections(target.rect.origin, view: view))
    }
}

/// The titles and the names of one edge, moved along with the squares.
private struct LabeledGridBand: View {
    let session: GridPuzzleSession
    let edge: BoardNames.Edge
    let labels: WholeGridLabels
    let icons: [ItemRef: ItemIcon]
    let letters: [ItemRef: String]
    let layout: LabeledGridLayout
    /// How much of the edge is in view.
    let length: CGFloat
    let scroll: BoardScrollState
    let touch: BoardTouch
    let onName: (ItemRef) -> Void

    private var definition: GridDefinition { session.definition }
    private var isTop: Bool { edge == .top }
    /// The room for this edge's names or icons.
    private var band: CGFloat { isTop ? layout.band.top : layout.band.side }
    /// The length of a square, and of a section, along this edge.
    private var square: CGFloat { isTop ? layout.square : layout.row }
    private var part: CGFloat { isTop ? layout.part.width : layout.part.height }

    var body: some View {
        let slid = isTop ? scroll.offset.x : scroll.offset.y
        let categories = isTop ? definition.columnCategories : definition.rowCategories
        ZStack(alignment: .topLeading) {
            ForEach(Array(categories.enumerated()), id: \.element) { index, category in
                title(category, at: index, slid: slid)
                if labels != .none {
                    ForEach(0..<definition.itemCount, id: \.self) { item in
                        let start = part * CGFloat(index) + square * CGFloat(item) - slid
                        if start > -square, start < length {
                            let middle = start + square / 2
                            label(ItemRef(category: category, item: item))
                                .position(x: isTop ? middle : layout.titleBand + band / 2,
                                          y: isTop ? layout.titleBand + band / 2 : middle)
                        }
                    }
                }
            }
        }
        .frame(width: isTop ? length : layout.left, height: isTop ? layout.head : length, alignment: .topLeading)
        .clipped()
        .contentShape(Rectangle())
    }

    /// A category's name. The side's is turned and reads upward.
    private func title(_ category: Int, at index: Int, slid: CGFloat) -> some View {
        let name = definition.categories[category].name
        let text = BoardFonts.measurer(size: layout.titleSize)
        let width = min(BoardTextFitting.minimalWidth(for: [name], lines: layout.titleLines, text: text) + 4, part)
        let middle = LabeledGridLayout.titleMiddle(at: index, part: part, length: width, offset: slid, room: length)
        return Text(name)
            .font(BoardFonts.font(size: layout.titleSize, isBold: true))
            .lineLimit(layout.titleLines)
            .multilineTextAlignment(.center)
            .minimumScaleFactor(0.6)
            .frame(width: width, height: layout.titleBand)
            .rotationEffect(.degrees(isTop ? 0 : -90))
            .frame(width: isTop ? width : layout.titleBand, height: isTop ? layout.titleBand : width)
            // A title is never cut off: it goes when its section has nearly gone.
            .opacity(LabeledGridLayout.showsTitle(at: index, part: part, length: width, offset: slid, room: length) ? 1 : 0)
            .position(x: isTop ? middle : layout.titleBand / 2, y: isTop ? layout.titleBand / 2 : middle)
            // Each square already says its section and its names.
            .accessibilityHidden(true)
    }

    private func label(_ item: ItemRef) -> some View {
        let isMentioned = session.highlightedItems.contains(item)
        let pressed = touch.press?.square
        let name = definition.name(of: item)
        return Button { onName(item) } label: {
            Group {
                if labels == .icons {
                    tile(item, name, isOutlined: isMentioned)
                } else {
                    words(name, isMentioned: isMentioned, isPressed: pressed?.a == item || pressed?.b == item)
                }
            }
            .frame(width: isTop ? square : band, height: isTop ? band : square)
            .background(isMentioned ? BoardColor.mentioned : .clear)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(name)
        .accessibilityValue(isMentioned ? "in the clue you're reading" : "")
        .accessibilityHint("Lists the clues about it")
    }

    private func tile(_ item: ItemRef, _ name: String, isOutlined: Bool) -> some View {
        ItemIconTile(icon: icons[item] ?? .suggested(for: name), name: name, letters: letters[item],
                     fontSize: layout.tile * (layout.tile < 18 ? 0.7 : 0.65), side: layout.tile, corner: layout.tile / 4)
            .overlay {
                if isOutlined { RoundedRectangle(cornerRadius: layout.tile / 4).stroke(PageColor.readingEdge, lineWidth: 2) }
            }
    }

    private func words(_ name: String, isMentioned: Bool, isPressed: Bool) -> some View {
        Text(name)
            .font(BoardFonts.font(size: layout.fontSize, isBold: isMentioned || isPressed))
            .foregroundStyle(isPressed ? BoardColor.blue : .primary)
            .lineLimit(isTop ? 1 : layout.sideLines)
            .multilineTextAlignment(isTop ? .leading : .trailing)
            .minimumScaleFactor(name.count > 20 ? 0.5 : 1)
            .padding(.horizontal, 4)
            .frame(width: band, height: square, alignment: isTop ? .leading : .trailing)
            .rotationEffect(.degrees(isTop ? -90 : 0))
    }
}
