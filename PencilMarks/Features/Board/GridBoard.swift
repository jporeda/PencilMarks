// The grid on screen: the squares with their names held at the side and
// the top, scrolling under the names only when they can't all show.

import Observation
import SwiftUI

/// How far the squares have been scrolled, in an object of its own so that
/// scrolling moves only the names.
@MainActor
@Observable
final class BoardScrollState {
    var offset: CGPoint = .zero
    /// Where the squares were when they left the screen, to come back to.
    @ObservationIgnored var returning: CGPoint = .zero
}

/// One section of a puzzle's grid, or the whole of the smallest grids.
struct GridBoard: View {
    let session: GridPuzzleSession
    let layout: BoardLayout
    let icons: [ItemRef: ItemIcon]
    var letters: [ItemRef: String] = [:]
    let touch: BoardTouch
    /// What Undo changed, to outline it.
    let undone: UndoNotice
    /// Called with a name the person tapped.
    let onName: (ItemRef) -> Void

    @State private var scroll = BoardScrollState()
    @State private var position = ScrollPosition()
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let content = BoardNamesContent(definition: session.definition, layout: layout, icons: icons, letters: letters,
                                        mentioned: session.highlightedItems)
        VStack(alignment: .leading, spacing: 0) {
            if layout.headTitleHeight > 0 {
                BoardCategoryNames(content: content, edge: .top).padding(.leading, layout.left)
            }
            HeldNames(content: content, edge: .top, touch: touch, scroll: scroll, onChoose: onName)
                .padding(.leading, layout.left)
            HStack(alignment: .top, spacing: 0) {
                if layout.sideTitleWidth > 0 { BoardCategoryNames(content: content, edge: .side) }
                HeldNames(content: content, edge: .side, touch: touch, scroll: scroll, onChoose: onName)
                squares
            }
        }
        .frame(width: layout.size.width, height: layout.size.height, alignment: .topLeading)
        .onChange(of: session.place.section) { reveal(animated: false, fromTop: true) }
        .onChange(of: session.place.square) { reveal(animated: true, fromTop: false) }
        .onChange(of: undone.count) { reveal(animated: true, fromTop: false) }
        .onAppear { reveal(animated: false, fromTop: false) }
    }

    @ViewBuilder
    private var squares: some View {
        let axes = layout.scrolling
        let content = BoardSquares(session: session, geometry: layout.geometry, touch: touch, scrolling: axes)
            .overlay { UndoOutlines(geometry: layout.geometry, undone: undone) }
        if axes.isEmpty {
            content
        } else {
            ScrollView(axes) { content }
                .scrollPosition($position)
                .scrollBounceBehavior(.basedOnSize, axes: [.horizontal, .vertical])
                .onScrollGeometryChange(for: CGPoint.self) { $0.contentOffset } action: { _, offset in
                    scroll.offset = offset
                }
                .frame(width: layout.viewport.width, height: layout.viewport.height)
                .overlay { HeldEdges(scrolling: axes).stroke(.primary, lineWidth: BoardPainter.thickLine).allowsHitTesting(false) }
        }
    }

    /// Scrolls the square last changed into view when it is in this section.
    private func reveal(animated: Bool, fromTop: Bool) {
        guard layout.scrollsAcross || layout.scrollsDown else { return }
        let start = fromTop ? .zero : scroll.offset
        let square = session.place.square.flatMap { layout.geometry.hit(for: $0) }
        let target = square.map { layout.geometry.offset(revealing: $0, in: layout.viewport, from: start) } ?? start
        guard target != scroll.offset else { return }
        withAnimation(animated && !reduceMotion ? .default : nil) { position.scrollTo(point: target) }
    }
}

/// The outline of squares that scroll, open on the sides where there is more.
private struct HeldEdges: Shape {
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

/// The names at one edge, moved along with the squares but never off their edge.
private struct HeldNames: View {
    let content: BoardNamesContent
    let edge: BoardNames.Edge
    let touch: BoardTouch
    let scroll: BoardScrollState
    let onChoose: (ItemRef) -> Void

    var body: some View {
        let layout = content.layout
        BoardNames(content: content, edge: edge, touch: touch, onChoose: onChoose)
            .offset(x: edge == .top ? -scroll.offset.x : 0, y: edge == .side ? -scroll.offset.y : 0)
            .frame(width: edge == .top ? layout.viewport.width : layout.sideWidth,
                   height: edge == .top ? layout.headHeight : layout.viewport.height, alignment: .topLeading)
            .clipped()
            .contentShape(Rectangle())
    }
}
