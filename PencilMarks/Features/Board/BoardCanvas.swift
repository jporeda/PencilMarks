// The drawn part of the board with its one touch layer: a Canvas of every
// square and mark, and a single tap gesture that finds the square touched.

import SwiftUI

/// Draws a board's squares for a geometry and reports where a tap lands,
/// measured from the board's top-left corner. One Canvas and one gesture
/// serve every square, so a tap redraws one picture instead of laying out
/// hundreds of views.
struct BoardCanvas: View {
    let session: GridPuzzleSession
    let geometry: BoardGeometry
    let onTap: (CGPoint) -> Void

    /// Extra canvas around the board so the thick rules on its outer
    /// edges, which straddle the edge, are drawn at full width.
    private static let bleed = BoardPainter.thickRule / 2

    var body: some View {
        // Read here, not inside the Canvas closure, so a change to the
        // marks is seen by this view and redraws it.
        let evaluation = session.evaluation
        Canvas { context, _ in
            context.translateBy(x: Self.bleed, y: Self.bleed)
            BoardPainter.draw(geometry, evaluation: evaluation, in: &context)
        }
        .frame(width: geometry.contentSize.width + Self.bleed * 2,
               height: geometry.contentSize.height + Self.bleed * 2)
        .contentShape(Rectangle())
        .gesture(SpatialTapGesture().onEnded { tap in
            onTap(CGPoint(x: tap.location.x - Self.bleed, y: tap.location.y - Self.bleed))
        })
        .padding(-Self.bleed)
        .accessibilityHidden(true)
    }
}
