// One section under the finger: the squares with their names held at the side and
// the top, scrolling under the names only when they can't all show.

import Observation
import SwiftUI

/// How far the squares have been scrolled, in an object of its own so that
/// scrolling moves only the names.
@MainActor
@Observable
final class BoardScrollState {
    private(set) var offset: CGPoint = .zero
    /// Where squares that just came on screen were told to scroll to, until they are there.
    @ObservationIgnored private var awaited: CGPoint?
    /// The squares are leaving the screen, and what still happens to them doesn't count.
    @ObservationIgnored private(set) var isLeaving = false

    /// For squares that come on screen or change their size: they are at a place from now on, whatever they
    /// report on their way there.
    func place(at offset: CGPoint) {
        (self.offset, awaited, isLeaving) = (offset, offset, false)
    }

    /// The squares said where they are.
    func report(_ offset: CGPoint) {
        if isLeaving { return }
        if let awaited, abs(awaited.x - offset.x) + abs(awaited.y - offset.y) > 0.5 { return }
        awaited = nil
        if self.offset != offset { self.offset = offset }
    }

    /// From here every place counts: a finger moves the squares, or they glide.
    func follow() { awaited = nil }

    /// Keeps the place for when the squares come back.
    func leave() { isLeaving = true }
}

/// One section of a puzzle's grid, or the whole of the smallest grids: what takes touches and speaks to VoiceOver.
struct GridBoard: View {
    let session: GridPuzzleSession
    let layout: BoardLayout
    let touch: BoardTouch
    /// What every tap does here. Nil for what the person chose.
    let tool: MarkTool?
    /// How far the squares have scrolled.
    let scroll: BoardScrollState
    /// What Undo would change, to show it.
    let nextUndo: UndoPreview
    /// Called with a name the person tapped.
    let onName: (ItemRef) -> Void

    @State private var position = ScrollPosition()
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ZStack(alignment: .topLeading) {
            names(.top).offset(x: layout.left, y: layout.headTitleHeight)
            names(.side).offset(x: layout.sideTitleWidth, y: layout.top)
            squares.offset(x: layout.left, y: layout.top)
        }
        .frame(width: layout.size.width, height: layout.size.height, alignment: .topLeading)
        .onChange(of: session.place.section) { reveal(with: nil, fromTop: true) }
        .onChange(of: session.place.square) { reveal(with: Timing.SectionSlides.toMarkedSquare, fromTop: false) }
        .onChange(of: nextUndo.shown) { reveal(with: Timing.SectionSlides.toUndo, fromTop: false) }
        .onAppear { reveal(with: nil, fromTop: true) }
    }

    private func names(_ edge: NameLean.Edge) -> some View {
        let isTop = edge == .top, columns = layout.geometry.columns
        let lean = isTop ? (columns.allSatisfy(layout.turned.contains) ? layout.lean : nil) : layout.sideLean
        return GridNameButtons(session: session, edge: edge, categories: isTop ? columns : layout.geometry.rows,
                               square: isTop ? layout.geometry.square.width : layout.geometry.square.height,
                               length: isTop ? layout.viewport.width : layout.viewport.height, band: isTop ? layout.headHeight + layout.icons.top : layout.sideWidth + layout.icons.side,
                               strip: NameStrip(edge: edge, lean: lean, straight: isTop ? layout.icons.top : layout.icons.side), scroll: scroll, onName: onName)
    }

    @ViewBuilder
    private var squares: some View {
        let axes = layout.scrolling
        let content = BoardSquares(session: session, geometry: layout.geometry, touch: touch, tool: tool, scrolling: axes, nextUndo: nextUndo)
        if axes.isEmpty {
            content
        } else {
            ScrollView(axes) { content }
                .scrollPosition($position)
                .scrollBounceBehavior(.basedOnSize, axes: [.horizontal, .vertical])
                .onScrollGeometryChange(for: CGPoint.self) { $0.contentOffset } action: { _, offset in
                    scroll.report(offset)
                }
                .onScrollPhaseChange { _, phase in if phase == .interacting { scroll.follow() } }
                .frame(width: layout.viewport.width, height: layout.viewport.height)
        }
    }

    /// Scrolls the square last changed into view when it is in this section. From the top is for squares that
    /// just came on screen, which report another place until they are there.
    private func reveal(with animation: Animation?, fromTop: Bool) {
        guard !scroll.isLeaving || fromTop else { return }
        guard layout.scrollsAcross || layout.scrollsDown else { return scroll.place(at: .zero) }
        let target = layout.offset(showing: nextUndo.squares.first(where: session.place.section.contains) ?? session.place.square, from: fromTop ? .zero : scroll.offset)
        guard fromTop || target != scroll.offset else { return }
        if fromTop { scroll.place(at: target) } else { scroll.follow() }
        withAnimation(reduceMotion ? nil : animation) { position.scrollTo(point: target) }
    }
}

extension BoardLayout {
    /// How far to scroll so that a square of these sections is in view, moving no more than needed.
    func offset(showing square: CellAddress?, from start: CGPoint) -> CGPoint {
        guard !scrolling.isEmpty else { return .zero }
        return square.flatMap { geometry.hit(for: $0) }.map { geometry.offset(revealing: $0, in: viewport, from: start) } ?? start
    }
}

/// The outline of squares that scroll, open on the sides where there is more.
struct HeldEdges: Shape {
    let scrolling: Axis.Set

    func path(in rect: CGRect) -> Path {
        let right = CGPoint(x: rect.maxX, y: rect.minY), bottom = CGPoint(x: rect.minX, y: rect.maxY)
        let corner = CGPoint(x: rect.maxX, y: rect.maxY)
        var path = Path()
        path.addLines([bottom, rect.origin, right])
        if !scrolling.contains(.horizontal) { path.addLines([right, corner]) }
        if !scrolling.contains(.vertical) { path.addLines([bottom, corner]) }
        return path
    }
}
