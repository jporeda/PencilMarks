// The board in the space it has: its squares scroll both ways when they
// are larger than that space, while the names down the left and across
// the top stay where they are, so a row or column can always be read.

import Observation
import SwiftUI

/// How far the board's squares have been scrolled. Kept in an object of
/// its own so that scrolling redraws only the names that follow it, not
/// the squares.
@MainActor
@Observable
final class BoardScrollState {
    var offset: CGPoint = .zero
}

/// Holds a board in the middle of the space it has. The squares scroll
/// when the board is larger than that space; the names are held at the
/// top and left edges (see `BoardPinning`).
struct BoardScroller<Elements: View>: View {
    let session: GridPuzzleSession
    let geometry: BoardGeometry
    let fonts: BoardFonts
    let margin: CGFloat
    /// A square to scroll into view, if it is on this board and out of sight.
    let reveal: BoardRevealRequest?
    /// Called with the square a tap lands on. Taps on names are ignored.
    let onTap: (BoardHit) -> Void
    /// What VoiceOver finds on the board, laid over the squares.
    @ViewBuilder let elements: Elements

    /// How much of its surroundings is shown with a square scrolled into view.
    private static var revealMargin: CGFloat { 8 }

    @State private var scroll = BoardScrollState()
    @State private var position = ScrollPosition()

    var body: some View {
        GeometryReader { proxy in
            let pinning = BoardPinning(geometry: geometry, viewport: proxy.size, margin: margin)
            ScrollView([.horizontal, .vertical]) {
                ZStack(alignment: .topLeading) {
                    BoardCanvas(session: session, geometry: geometry) { point in
                        // Read at the time of the tap, so scrolling does not redraw the squares.
                        guard !pinning.isUnderNames(point, scrolledBy: scroll.offset),
                              let hit = geometry.hit(at: point) else { return }
                        onTap(hit)
                    }
                    elements
                }
                .frame(width: geometry.contentSize.width, height: geometry.contentSize.height)
                .padding(margin)
                .frame(minWidth: proxy.size.width, minHeight: proxy.size.height, alignment: .top)
            }
            .scrollPosition($position)
            .scrollBounceBehavior(.basedOnSize, axes: [.horizontal, .vertical])
            .onScrollGeometryChange(for: CGPoint.self) { scrolled in
                CGPoint(x: scrolled.contentOffset.x + scrolled.contentInsets.leading,
                        y: scrolled.contentOffset.y + scrolled.contentInsets.top)
            } action: { _, offset in
                scroll.offset = offset
            }
            .overlay(alignment: .topLeading) {
                // VoiceOver reads names as part of each square, not on their own.
                BoardPinnedNames(definition: session.definition, geometry: geometry, fonts: fonts,
                                 pinning: pinning, scroll: scroll)
                    .accessibilityElement(children: .ignore)
                    .accessibilityHidden(true)
            }
            // Keep the board from showing through bars and buttons placed around it.
            .clipped()
            .onChange(of: reveal, initial: true) { _, request in
                show(request, pinning: pinning)
            }
        }
    }

    /// Scrolls a square into view, clear of the names, when it is on this board.
    private func show(_ request: BoardRevealRequest?, pinning: BoardPinning) {
        guard let request, let hit = geometry.hit(for: request.address),
              let square = geometry.frame(of: hit) else { return }
        // A little of its neighbours too, so the square is not hard against an edge.
        let target = pinning.offset(revealing: square.insetBy(dx: -Self.revealMargin, dy: -Self.revealMargin),
                                    from: scroll.offset)
        guard target != scroll.offset else { return }
        withAnimation { position.scrollTo(point: target) }
    }
}

/// The board's names, held over the scrolling squares: the names down the
/// left follow the squares up and down only, the names across the top
/// follow them sideways only, and the corner between them stays put.
/// Touches pass through, so dragging on a name still scrolls the board.
private struct BoardPinnedNames: View {
    let definition: GridDefinition
    let geometry: BoardGeometry
    let fonts: BoardFonts
    let pinning: BoardPinning
    let scroll: BoardScrollState

    /// How far the names' backing reaches past the first square's edge,
    /// to cover the half of the thick rule that lies outside the squares.
    private static let overlap = BoardPainter.thickRule / 2

    var body: some View {
        let offset = scroll.offset
        let viewport = pinning.viewport
        let edge = pinning.namesEdge(scrolledBy: offset)
        // Where the board's corner would be for each part: the side names
        // move up and down with the squares, the top names sideways.
        let held = CGPoint(x: edge.x - geometry.gridOrigin.x, y: edge.y - geometry.gridOrigin.y)
        let moving = pinning.viewportPoint(of: .zero, scrolledBy: offset)
        let right = edge.x + Self.overlap
        let bottom = edge.y + Self.overlap
        ZStack(alignment: .topLeading) {
            pane(.side, headers: geometry.sideHeaders, corner: CGPoint(x: held.x, y: moving.y),
                 clip: CGRect(x: 0, y: bottom, width: right, height: viewport.height - bottom))
            pane(.top, headers: geometry.topHeaders, corner: CGPoint(x: moving.x, y: held.y),
                 clip: CGRect(x: right, y: 0, width: viewport.width - right, height: bottom))
            pane(.corner, headers: [], corner: held, clip: CGRect(x: 0, y: 0, width: right, height: bottom))
        }
        .frame(width: viewport.width, height: viewport.height, alignment: .topLeading)
        .allowsHitTesting(false)
    }

    /// One part of the names on an opaque backing, with the board's
    /// top-left corner at `corner`, showing only what lies inside `clip`.
    /// Its category names keep to the part of their band that is in view.
    private func pane(_ part: BoardNamePart, headers: [BoardLabel], corner: CGPoint, clip: CGRect) -> some View {
        BoardNameBand(definition: definition, geometry: geometry, fonts: fonts, part: part)
            .equatable()
            .overlay(alignment: .topLeading) {
                BoardHeaderNames(
                    definition: definition,
                    headers: pinning.heldHeaders(headers, acrossTop: part == .top, scrolledBy: scroll.offset,
                                                 need: headerLength),
                    isTurned: part == .side, font: fonts.headerFont, boardSize: geometry.contentSize)
            }
            .offset(x: corner.x - clip.minX, y: corner.y - clip.minY)
            .frame(width: max(0, clip.width), height: max(0, clip.height), alignment: .topLeading)
            .background(Color(uiColor: .secondarySystemBackground))
            .clipped()
            .offset(x: clip.minX, y: clip.minY)
    }

    /// The length a category name needs to show on one line in its band.
    private func headerLength(_ header: BoardLabel) -> CGFloat {
        guard definition.categories.indices.contains(header.category) else { return 0 }
        return BoardTextFitting.singleLineWidth(of: definition.categories[header.category].name,
                                                text: fonts.headerMeasurer) + BoardLayoutSolver.labelPadding
    }
}
