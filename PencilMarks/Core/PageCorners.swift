// Where the four corners of a page are in a photo, and how a finger moves them.

import CoreGraphics

/// The corners of a page in a photo, as shares of its width and height from the top left.
/// They always make a shape without dents, as a page can't be made straight from any other.
struct PageCorners: Equatable, Sendable {
    enum Place: Int, CaseIterable, Sendable {
        case topLeft, topRight, bottomRight, bottomLeft
    }

    /// In the order of `Place`, which goes round.
    private(set) var points: [CGPoint]

    /// The whole photo.
    static let whole = PageCorners(uncheckedPoints: [CGPoint(x: 0, y: 0), CGPoint(x: 1, y: 0), CGPoint(x: 1, y: 1), CGPoint(x: 0, y: 1)])

    /// Nil when the points don't make a page that can be cut out.
    init?(topLeft: CGPoint, topRight: CGPoint, bottomRight: CGPoint, bottomLeft: CGPoint) {
        let points = [topLeft, topRight, bottomRight, bottomLeft].map(Self.inside)
        guard Self.isPage(points) else { return nil }
        self.init(uncheckedPoints: points)
    }

    private init(uncheckedPoints: [CGPoint]) { points = uncheckedPoints }

    subscript(corner: Place) -> CGPoint { points[corner.rawValue] }

    /// The corners with one of them somewhere else, kept inside the photo. They stay as they are
    /// where that would fold the page over.
    func moving(_ corner: Place, to point: CGPoint) -> PageCorners {
        var moved = points
        moved[corner.rawValue] = Self.inside(point)
        return Self.isPage(moved) ? PageCorners(uncheckedPoints: moved) : self
    }

    /// The corner closest to a place, in a photo shown at `size`.
    func nearest(to place: CGPoint, in size: CGSize) -> Place {
        func distance(_ corner: Place) -> CGFloat {
            hypot(self[corner].x * size.width - place.x, self[corner].y * size.height - place.y)
        }
        return Place.allCases.min { distance($0) < distance($1) } ?? .topLeft
    }

    private static func inside(_ point: CGPoint) -> CGPoint {
        CGPoint(x: min(max(point.x, 0), 1), y: min(max(point.y, 0), 1))
    }

    /// Every corner turns the same way, and none is nearly flat or nearly on another.
    private static func isPage(_ points: [CGPoint]) -> Bool {
        points.indices.allSatisfy { index in
            let before = points[(index + 3) % 4], here = points[index], after = points[(index + 1) % 4]
            return (here.x - before.x) * (after.y - here.y) - (here.y - before.y) * (after.x - here.x) > 0.004
        }
    }
}
