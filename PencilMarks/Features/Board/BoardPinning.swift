// Where the board's names stay while its squares scroll: the names down
// the left and across the top are held at the edges of the space the
// board has, so a row or column can always be read. Also which square
// undo or redo changed, and how far to scroll to show it. Pure maths,
// no views.

import CoreGraphics
import Foundation

/// How a board sits in the space it scrolls in, and where its names are
/// held while it scrolls. Points called "board" points are measured from
/// the board's top-left corner (as in `BoardGeometry`); "viewport" points
/// from the top-left corner of the space the board scrolls in.
struct BoardPinning: Equatable, Sendable {
    /// The top-left corner of the first square, in board points.
    var gridOrigin: CGPoint
    /// The size of the whole board, names included.
    var contentSize: CGSize
    /// The side of one square.
    var cell: CGFloat
    /// The space the board scrolls in.
    var viewport: CGSize
    /// Clear space kept around the board inside the scrolling area.
    var margin: CGFloat

    /// How many squares must stay in view beside held names. With less
    /// room than this the names scroll with the squares instead, so the
    /// squares can still be reached.
    static let fewestSquaresBesideNames: CGFloat = 2

    init(geometry: BoardGeometry, viewport: CGSize, margin: CGFloat) {
        gridOrigin = geometry.gridOrigin
        contentSize = geometry.contentSize
        cell = geometry.cell
        self.viewport = viewport
        self.margin = margin
    }

    /// Where the board's top-left corner is in the viewport before any
    /// scrolling: centred across when it is narrower than the viewport,
    /// otherwise one margin in.
    var contentOrigin: CGPoint {
        CGPoint(x: max(margin, (viewport.width - contentSize.width) / 2), y: margin)
    }

    /// True when the names down the left stay put as the board scrolls sideways.
    var pinsSideNames: Bool {
        viewport.width - (contentOrigin.x + gridOrigin.x) >= cell * Self.fewestSquaresBesideNames
    }

    /// True when the names across the top stay put as the board scrolls up and down.
    var pinsTopNames: Bool {
        viewport.height - (contentOrigin.y + gridOrigin.y) >= cell * Self.fewestSquaresBesideNames
    }

    /// The furthest the board can scroll each way.
    var largestOffset: CGPoint {
        CGPoint(x: max(0, contentSize.width + margin * 2 - viewport.width),
                y: max(0, contentSize.height + margin * 2 - viewport.height))
    }

    /// The scrolling that the held names ignore: all of it on an axis
    /// whose names are held, none where the names scroll with the squares.
    private func ignoredScroll(_ offset: CGPoint) -> CGPoint {
        CGPoint(x: pinsSideNames ? offset.x : 0, y: pinsTopNames ? offset.y : 0)
    }

    /// The viewport point where the names end and the squares begin, when
    /// the board is scrolled by `offset`: x is the right edge of the names
    /// down the left, y the bottom edge of the names across the top.
    func namesEdge(scrolledBy offset: CGPoint) -> CGPoint {
        let ignored = ignoredScroll(offset)
        return CGPoint(x: contentOrigin.x + gridOrigin.x - (offset.x - ignored.x),
                       y: contentOrigin.y + gridOrigin.y - (offset.y - ignored.y))
    }

    /// Where a board point is in the viewport when the board is scrolled by `offset`.
    func viewportPoint(of boardPoint: CGPoint, scrolledBy offset: CGPoint) -> CGPoint {
        CGPoint(x: contentOrigin.x + boardPoint.x - offset.x, y: contentOrigin.y + boardPoint.y - offset.y)
    }

    /// True when a board point is hidden under the names. A touch there
    /// lands on a name, not on the square that has scrolled beneath it.
    func isUnderNames(_ boardPoint: CGPoint, scrolledBy offset: CGPoint) -> Bool {
        let point = viewportPoint(of: boardPoint, scrolledBy: offset)
        let edge = namesEdge(scrolledBy: offset)
        return point.x < edge.x || point.y < edge.y
    }

    /// The stretch of a band (a category's rows or columns, as a range
    /// along the board) that its category name is drawn in, given the
    /// stretch of the board that is in view. The name follows the part of
    /// its band that is in view, like a section heading in a list, and
    /// always keeps `need` of room, so it is pushed out of view only as
    /// the last of its band leaves.
    static func heldSpan(of band: ClosedRange<CGFloat>, visible: ClosedRange<CGFloat>,
                         need: CGFloat) -> ClosedRange<CGFloat> {
        let room = min(max(0, need), band.upperBound - band.lowerBound)
        let low = min(max(band.lowerBound, visible.lowerBound), band.upperBound - room)
        let high = max(low + room, min(band.upperBound, visible.upperBound))
        return low...high
    }

    /// The category names of a band of headers, each moved to the part of
    /// its band that is in view when the board is scrolled by `offset`.
    /// `acrossTop` is true for the names above the squares, false for
    /// those at the left; `need` gives the length a name needs.
    func heldHeaders(_ headers: [BoardLabel], acrossTop: Bool, scrolledBy offset: CGPoint,
                     need: (BoardLabel) -> CGFloat) -> [BoardLabel] {
        let edge = namesEdge(scrolledBy: offset)
        let corner = viewportPoint(of: .zero, scrolledBy: offset)
        let first = acrossTop ? edge.x - corner.x : edge.y - corner.y
        let last = max(first, acrossTop ? viewport.width - corner.x : viewport.height - corner.y)
        return headers.map { header in
            var held = header
            let band = acrossTop ? header.frame.minX...header.frame.maxX : header.frame.minY...header.frame.maxY
            let span = Self.heldSpan(of: band, visible: first...last, need: need(header))
            if acrossTop {
                held.frame.origin.x = span.lowerBound
                held.frame.size.width = span.upperBound - span.lowerBound
            } else {
                held.frame.origin.y = span.lowerBound
                held.frame.size.height = span.upperBound - span.lowerBound
            }
            return held
        }
    }

    /// The scroll offset nearest to `offset` that shows a whole board
    /// rectangle (a square) clear of the names. When the rectangle cannot
    /// all be shown, its top-left corner wins.
    func offset(revealing rect: CGRect, from offset: CGPoint) -> CGPoint {
        func along(current: CGFloat, low: CGFloat, high: CGFloat, origin: CGFloat, names: CGFloat,
                   namesAreHeld: Bool, length: CGFloat, largest: CGFloat) -> CGFloat {
            // Far enough that the far edge is inside the viewport...
            let atLeast = origin + high - length
            // ...and no further than keeps the near edge clear of held names.
            let atMost = low - (namesAreHeld ? names : -origin)
            return min(max(0, largest), max(0, min(max(current, atLeast), atMost)))
        }
        return CGPoint(
            x: along(current: offset.x, low: rect.minX, high: rect.maxX, origin: contentOrigin.x,
                     names: gridOrigin.x, namesAreHeld: pinsSideNames, length: viewport.width, largest: largestOffset.x),
            y: along(current: offset.y, low: rect.minY, high: rect.maxY, origin: contentOrigin.y,
                     names: gridOrigin.y, namesAreHeld: pinsTopNames, length: viewport.height, largest: largestOffset.y))
    }
}

/// Finds the square that an undo or a redo changed.
enum BoardReveal {
    /// The square changed when `old` became `new` by one undo or one redo,
    /// or nil for any other change (a tap, a restart, no change). Read from
    /// the history: an undo moves the latest change to the redo history, a
    /// redo moves it back.
    static func squareChangedByUndoOrRedo(from old: GridWork, to new: GridWork) -> CellAddress? {
        let undone = old.undoStack.count - new.undoStack.count
        let redone = old.redoStack.count - new.redoStack.count
        if undone == 1, redone == -1, let change = new.redoStack.last, change == old.undoStack.last {
            return change.address
        }
        if undone == -1, redone == 1, let change = new.undoStack.last, change == old.redoStack.last {
            return change.address
        }
        return nil
    }
}

/// A request to bring one square into view. Each request has its own
/// number, so asking for the same square twice is seen as two requests.
struct BoardRevealRequest: Equatable, Sendable {
    var address: CellAddress
    var serial: Int
}
