// The whole grid under the finger, played like one section. Its titles, names and icons stay in
// place while the squares slide under them.

import SwiftUI

/// Every section, marked the same way as one. It slides only when it is
/// larger than its room, and is as wide as that.
///
/// It takes touches and speaks to VoiceOver, always where the grid ends up. `GridPicture` draws the grid and
/// moves there, so no touch is lost on the way.
struct LabeledGrid: View {
    let session: GridPuzzleSession
    let layout: LabeledGridLayout
    /// The most room there is.
    let room: CGSize
    let touch: BoardTouch
    let slide: WholeGridScroll
    /// A section is being chosen, for which `SectionChooser` lies over this.
    let isChoosing: Bool
    let nextUndo: UndoPreview
    /// Called with a name the person tapped.
    let onName: (ItemRef) -> Void
    /// Called with a category whose title the person tapped, which they can when there are no names or icons.
    let onTitle: (Int) -> Void

    @State private var position = ScrollPosition()
    /// The open section is about to change because of a tap in it, which must not move the squares.
    @State private var isFollowingTap = false
    @Environment(\.accessibilityReduceMotion) private var reducesMotion
    @Environment(\.areControlsOff) private var isOff

    private var scroll: BoardScrollState { slide.state }
    /// The room for the squares.
    private var view: CGSize { layout.view(in: room) }

    private var axes: Axis.Set {
        var axes: Axis.Set = []
        if layout.squares.width > view.width { axes.insert(.horizontal) }
        if layout.squares.height > view.height { axes.insert(.vertical) }
        return axes
    }

    /// What moves the open section or square, together, since showing what Undo would change moves several.
    private struct Place: Equatable {
        var section: GridBlock
        var square: CellAddress?
        var nextUndo: Int
    }

    var body: some View {
        ZStack(alignment: .topLeading) {
            if layout.labels == .titles {
                LabeledGridTitleButtons(definition: session.definition, layout: layout, view: view, scroll: scroll, onTitle: onTitle)
            }
            if layout.labels.hasItems {
                names(.top).offset(x: layout.left, y: layout.titleBand)
                names(.side).offset(x: layout.titleBand, y: layout.head)
            }
            squares.offset(x: layout.left, y: layout.head)
        }
        .frame(width: layout.left + view.width, height: layout.head + view.height, alignment: .topLeading)
        .allowsHitTesting(!isChoosing)
        // Not hidden as a whole: that would make it one element, which also covers the buttons in its empty corner.
        .environment(\.areControlsOff, isChoosing || isOff)
        .onAppear {
            slide(to: slide.change(to: layout, view: view), with: nil, isNew: true)
        }
        .onChange(of: Place(section: session.place.section, square: session.place.square, nextUndo: nextUndo.shown)) { old, new in
            if old.nextUndo != new.nextUndo { showNextUndo() } else if old.square != new.square { follow(new.square) } else {
                if !isFollowingTap { reveal(with: Timing.WholeGridSlides.toOpenedSection) }
                isFollowingTap = false
            }
        }
        .onChange(of: layout) { slide(to: slide.change(to: layout, view: view), with: nil, isNew: true) }
    }

    private func names(_ edge: NameLean.Edge) -> some View {
        let isTop = edge == .top
        return GridNameButtons(session: session, edge: edge, categories: isTop ? session.definition.columnCategories : session.definition.rowCategories,
                               square: isTop ? layout.square : layout.row, length: isTop ? view.width : view.height, band: isTop ? layout.band.top : layout.band.side,
                               strip: NameStrip(edge: edge, lean: isTop ? layout.lean : layout.sideLean, straight: layout.iconBand),
                               scroll: scroll, onName: onName)
    }

    // MARK: Squares

    @ViewBuilder
    private var squares: some View {
        let axes = axes
        let geometry = layout.geometry(of: session.definition)
        let content = BoardSquares(session: session, geometry: geometry, touch: touch, tool: nil, scrolling: axes, nextUndo: nextUndo)
        if axes.isEmpty {
            content
        } else {
            ScrollView(axes) {
                content.overlay(alignment: .topLeading) {
                    StaircaseCornerMap(session: session, layout: layout, view: view, scroll: scroll, onChoose: show)
                        .modifier(MovesWithGrid(value: layout.labels) { _, _ in
                            MoveTimes(moves: Timing.WholeGridSwitches.mapMoves, fadesInstead: Timing.WholeGridSwitches.mapFadesInstead)
                        })
                        .opacity(isChoosing ? 0 : 1)
                        .modifier(MovesWithGrid(value: isChoosing) { _, starts in
                            starts ? MoveTimes(moves: Timing.ZoomStarts.mapFades, fadesInstead: Timing.ZoomStarts.mapFadesInstead)
                                : MoveTimes(moves: Timing.ZoomCanceled.mapFades, fadesInstead: Timing.ZoomCanceled.mapFadesInstead)
                        })
                        .accessibilityHidden(isChoosing)
                }
            }
            .scrollPosition($position)
            .scrollTargetBehavior(StaysOnSections(layout: layout, view: view))
            .scrollBounceBehavior(.basedOnSize, axes: [.horizontal, .vertical])
            .scrollIndicatorsFlash(onAppear: true)
            .scrollIndicatorsFlash(trigger: layout.labels)
            .onScrollGeometryChange(for: CGPoint.self) { $0.contentOffset } action: { _, offset in
                scroll.report(offset)
            }
            .onScrollPhaseChange { _, phase in if phase == .interacting { scroll.follow() } }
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
        slide(to: geometry.offset(revealing: hit, in: view, from: scroll.offset), with: Timing.WholeGridSlides.toMarkedSquare)
    }

    /// Goes to a section chosen on the map, also when it was open and has slid out of view.
    private func show(_ section: GridBlock) {
        if section == session.place.section { reveal(with: Timing.WholeGridSlides.backToOpenSection) } else { session.open(section) }
    }

    /// Slides so that the open section is in view, unless at least half of it is.
    private func reveal(with animation: Animation) {
        guard let frame = layout.geometry(of: session.definition).frame(of: session.place.section) else { return }
        slide(to: LabeledGridLayout.offset(returningTo: frame, in: view, of: layout.squares, from: scroll.offset), with: animation)
    }

    /// Slides to what Undo would change in the section it opened, unless all of that is in view. A restart was everywhere.
    private func showNextUndo() {
        guard nextUndo.change?.action != .restart else { return }
        let geometry = layout.geometry(of: session.definition), section = session.place.section
        let frames = nextUndo.squares.filter(section.contains).compactMap { geometry.hit(for: $0).flatMap(geometry.frame(of:)) }
        slide(to: LabeledGridLayout.offset(showing: frames, of: geometry.frame(of: section), in: view, of: layout.squares, from: scroll.offset),
              with: Timing.WholeGridSlides.toUndo)
    }

    /// `isNew` is for squares that just came on screen or got another size. Until they are where they were told to
    /// go, they report places that nobody sees.
    private func slide(to target: CGPoint, with animation: Animation?, isNew: Bool = false) {
        guard isNew || !scroll.isLeaving else { return }
        guard !axes.isEmpty else { return scroll.place(at: .zero) }
        let target = layout.wholeSquares(target)
        guard isNew || target != scroll.offset else { return }
        if isNew { scroll.place(at: target) } else { scroll.follow() }
        withAnimation(reducesMotion ? nil : animation) { position.scrollTo(point: target) }
    }
}

/// Opens a category from anywhere along the band beside its sections, as the band is thin.
private struct LabeledGridTitleButtons: View {
    let definition: GridDefinition
    let layout: LabeledGridLayout
    let view: CGSize
    let scroll: BoardScrollState
    let onTitle: (Int) -> Void
    @Environment(\.areControlsOff) private var isOff

    var body: some View {
        ForEach(Array(definition.columnCategories.enumerated()), id: \.element) { index, category in button(category, at: index, isTop: true) }
        ForEach(Array(definition.rowCategories.enumerated()), id: \.element) { index, category in button(category, at: index, isTop: false) }
    }

    @ViewBuilder
    private func button(_ category: Int, at index: Int, isTop: Bool) -> some View {
        let part = isTop ? layout.part.width : layout.part.height
        if let target = LabeledGridLayout.titleTarget(at: index, part: part, offset: isTop ? scroll.offset.x : scroll.offset.y,
                                                      room: isTop ? view.width : view.height) {
            let long = target.end - target.start
            Button { onTitle(category) } label: { Color.clear.contentShape(Rectangle()) }
                .buttonStyle(TitleButtonStyle())
                .disabled(isOff)
                .frame(width: isTop ? long : layout.left, height: isTop ? layout.head : long)
                .offset(x: isTop ? layout.left + target.start : 0, y: isTop ? 0 : layout.head + target.start)
                .accessibilityLabel(definition.categories[category].name)
                .accessibilityHint("Shows this category")
                .accessibilityHidden(isOff)
        }
    }
}

/// Tints the band beside a section while its title is pressed.
private struct TitleButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label.background(BoardColor.pressedName.opacity(configuration.isPressed ? 1 : 0), in: .rect(cornerRadius: Corner.gridTitle))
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
