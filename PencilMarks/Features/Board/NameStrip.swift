// The places of names beside the squares: what they are tinted in and take taps in.

import SwiftUI

/// The strip of a leaning name, or the whole rectangle where the slope is 0. Over the whole band it is all the strips together.
struct NameStrip: Shape {
    let edge: NameLean.Edge
    /// How far the strip moves for each point it is farther from the squares.
    var slope: CGFloat = 0
    /// The part at the squares that stands straight, for an icon between them and the name.
    var straight: CGFloat = 0

    init(edge: NameLean.Edge, slope: CGFloat, straight: CGFloat = 0) { (self.edge, self.slope, self.straight) = (edge, slope, straight) }

    init(edge: NameLean.Edge, lean: NameLean?, straight: CGFloat = 0) { self.init(edge: edge, slope: lean?.slope ?? 0, straight: straight) }

    func path(in rect: CGRect) -> Path {
        guard slope > 0 else { return Path(rect) }
        let parts = rect.divided(atDistance: max(0, straight), from: edge == .top ? .maxYEdge : .maxXEdge)
        var path = Path(NameLean.strip(over: parts.remainder, edge: edge, slope: slope))
        path.addRect(parts.slice)
        return path
    }
}
