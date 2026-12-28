// The whole grid, played like one section. Its titles and names stay in
// place while the squares slide under them.

import SwiftUI

/// Every section, marked the same way as one. It slides only when it is
/// larger than its room.
struct LabeledGrid: View {
    let session: GridPuzzleSession
    let labels: WholeGridLabels
    let icons: [ItemRef: ItemIcon]
    /// Drawn in place of icons that look like another's.
    let letters: [ItemRef: String]
    let layout: LabeledGridLayout
    /// The most room there is.
    let room: CGSize
    /// The open section has a blue outline.
    let outlinesOpen: Bool
    let touch: BoardTouch
    /// How far the squares have slid, kept while one section shows.
    let scroll: BoardScrollState
    let choice: SectionChoice
    let undone: UndoNotice
    /// Called with a name the person tapped.
    let onName: (ItemRef) -> Void
    /// Called with a category whose title the person tapped, which they can when there are no names or icons.
    let onTitle: (Int) -> Void
    /// Called with the section chosen to zoom in on.
    let onZoom: (GridBlock) -> Void

    @State private var position = ScrollPosition()
    /// The open section is about to change because of a tap in it, which must not move the squares.
    @State private var isFollowingTap = false
    /// The square at the top left when the labels last changed, and how far that slid the
    /// squares. The way round through all labels ends where it began.
    @State private var kept: (first: CGPoint, offset: CGPoint)?
    @Environment(\.accessibilityReduceMotion) private var reducesMotion

    /// The room for the squares.
    private var view: CGSize { layout.view(in: room) }

    private var axes: Axis.Set {
        var axes: Axis.Set = []
        if layout.squares.width > view.width { axes.insert(.horizontal) }
        if layout.squares.height > view.height { axes.insert(.vertical) }
        return axes
    }

    /// What moves the open section or square, together, since one Undo changes several.
    private struct Place: Equatable {
        var section: GridBlock
        var square: CellAddress?
        var undone: Int
    }

    var body: some View {
        // While a section is chosen the grid stays as it is, under the buttons, so it is
        // where it was when that is canceled.
        let isRedrawn = choice.isOn && !axes.isEmpty
        VStack(alignment: .leading, spacing: 0) {
            band(.top).padding(.leading, layout.left)
            HStack(alignment: .top, spacing: 0) {
                band(.side)
                squares
            }
        }
        .opacity(isRedrawn ? 0 : 1)
        .allowsHitTesting(!choice.isOn)
        // Not hidden as a whole: that would make it one element, which also covers the buttons in its empty corner.
        .environment(\.areControlsOff, choice.isOn)
        .overlay(alignment: .topLeading) {
            if choice.isOn {
                SectionChooser(session: session, layout: isRedrawn ? everySection : layout, isRedrawn: isRedrawn,
                               hasNames: labels != .none && !isRedrawn, hasTitleButtons: labels == .none, choice: choice, onOpen: onZoom)
            }
        }
        .onAppear { reveal(from: scroll.returning, isAnimated: false, isNew: true) }
        .onDisappear { scroll.returning = scroll.offset }
        .onChange(of: Place(section: session.place.section, square: session.place.square, undone: undone.count)) { old, new in
            if old.undone != new.undone { showUndone() } else if old.square != new.square { follow(new.square) } else {
                if !isFollowingTap { reveal(from: scroll.offset, isAnimated: !reducesMotion) }
                isFollowingTap = false
            }
        }
        .onChange(of: layout) { old, _ in keepFirstSquare(of: old) }
    }

    /// The grid with all of it in view, in the room this one takes.
    private var everySection: LabeledGridLayout {
        .everySection(of: session.definition, page: CGSize(width: layout.left + view.width, height: layout.head + view.height))
    }

    private func band(_ edge: BoardNames.Edge) -> some View {
        LabeledGridBand(session: session, edge: edge, labels: labels, icons: icons, letters: letters, layout: layout,
                        length: edge == .top ? view.width : view.height, scroll: scroll, touch: touch,
                        lit: choice.pressed.map { [$0.rowCategory, $0.columnCategory] } ?? [], onName: onName, onTitle: onTitle)
    }

    // MARK: Squares

    @ViewBuilder
    private var squares: some View {
        let axes = axes
        let geometry = layout.geometry(of: session.definition)
        let content = BoardSquares(session: session, geometry: geometry, touch: touch, scrolling: axes)
            .overlay(alignment: .topLeading) {
                if outlinesOpen, let frame = geometry.frame(of: session.place.section) {
                    Rectangle().stroke(PageColor.link, lineWidth: 3)
                        .frame(width: frame.width, height: frame.height)
                        .offset(x: frame.minX, y: frame.minY)
                        .allowsHitTesting(false)
                        .accessibilityHidden(true)
                }
            }
            .overlay { UndoOutlines(geometry: geometry, undone: undone) }
        if axes.isEmpty {
            content
        } else {
            ScrollView(axes) {
                content.overlay(alignment: .topLeading) {
                    StaircaseCornerMap(session: session, layout: layout, view: view, scroll: scroll, onChoose: show)
                        .accessibilityHidden(choice.isOn)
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

    /// Makes the section of the square last marked the open one, so that it stays open when Zoom leaves the whole grid.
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

    /// Goes to a section chosen on the map, also when it was open and has slid out of view.
    private func show(_ section: GridBlock) {
        if section == session.place.section { reveal(from: scroll.offset, isAnimated: !reducesMotion) } else { session.open(section) }
    }

    /// Slides so that the open section is in view, unless at least half of it is.
    private func reveal(from offset: CGPoint, isAnimated: Bool, isNew: Bool = false) {
        guard let frame = layout.geometry(of: session.definition).frame(of: session.place.section) else { return }
        slide(to: LabeledGridLayout.offset(returningTo: frame, in: view, of: layout.squares, from: offset),
              isAnimated: isAnimated, isNew: isNew)
    }

    /// Slides to what Undo changed in the section it opened, unless all of that is in view.
    private func showUndone() {
        let geometry = layout.geometry(of: session.definition), section = session.place.section
        let frames = undone.squares.filter(section.contains).compactMap { geometry.hit(for: $0).flatMap(geometry.frame(of:)) }
        slide(to: LabeledGridLayout.offset(showing: frames, of: geometry.frame(of: section), in: view, of: layout.squares, from: scroll.offset),
              isAnimated: !reducesMotion)
    }

    /// Keeps the same square at the top left when the squares get another size.
    private func keepFirstSquare(of old: LabeledGridLayout) {
        let first = kept.flatMap { $0.offset == scroll.offset ? $0.first : nil } ?? old.firstSquare(at: scroll.offset)
        let offset = layout.offset(ofFirst: first, view: view)
        kept = (first, offset)
        slide(to: offset, isAnimated: false)
    }

    /// `isNew` is for squares that just came on screen, whose place isn't known yet.
    private func slide(to target: CGPoint, isAnimated: Bool, isNew: Bool = false) {
        guard !axes.isEmpty else {
            scroll.offset = .zero
            return
        }
        let target = layout.wholeSquares(target)
        guard isNew || target != scroll.offset else { return }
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
struct LabeledGridBand: View {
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
    /// The categories whose titles are lit, because their section is under the finger.
    var lit: Set<Int> = []
    let onName: (ItemRef) -> Void
    let onTitle: (Int) -> Void
    @Environment(\.areControlsOff) private var isOff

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
                if labels == .none {
                    titleButton(category, at: index, slid: slid)
                } else {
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
            .foregroundStyle(lit.contains(category) ? PageColor.card : .primary)
            .background { if lit.contains(category) { RoundedRectangle(cornerRadius: 6).fill(PageColor.link) } }
            .rotationEffect(.degrees(isTop ? 0 : -90))
            .frame(width: isTop ? width : layout.titleBand, height: isTop ? layout.titleBand : width)
            // A title is never cut off: it goes when its section has nearly gone.
            .opacity(LabeledGridLayout.showsTitle(at: index, part: part, length: width, offset: slid, room: length) ? 1 : 0)
            .position(x: isTop ? middle : layout.titleBand / 2, y: isTop ? layout.titleBand / 2 : middle)
            // Each square already says its section and its names.
            .accessibilityHidden(true)
    }

    /// Opens a category from anywhere along the band beside its sections, as the band is thin.
    @ViewBuilder
    private func titleButton(_ category: Int, at index: Int, slid: CGFloat) -> some View {
        if let target = LabeledGridLayout.titleTarget(at: index, part: part, offset: slid, room: length) {
            let long = target.end - target.start, middle = (target.start + target.end) / 2
            Button { onTitle(category) } label: { Color.clear.contentShape(Rectangle()) }
                .buttonStyle(TitleButtonStyle())
                .frame(width: isTop ? long : layout.left, height: isTop ? layout.head : long)
                .position(x: isTop ? middle : layout.left / 2, y: isTop ? layout.head / 2 : middle)
                .accessibilityLabel(definition.categories[category].name)
                .accessibilityHint("Shows this category")
                .accessibilityHidden(isOff)
        }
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
        .accessibilityHint("Shows it with the others of its category")
        .accessibilityHidden(isOff)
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

/// Tints the band beside a section while its title is pressed.
private struct TitleButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label.background(PageColor.link.opacity(configuration.isPressed ? 0.25 : 0), in: .rect(cornerRadius: 6))
    }
}
