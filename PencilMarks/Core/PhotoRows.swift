// Where the rows of a page with all photos are, so that scrolling stops with one right under the header.

import CoreGraphics

/// Rows of known heights, one under the other in a room that scrolls.
struct PhotoRows: Equatable {
    static let gap: CGFloat = 14

    /// Where each row starts, from the top of the first.
    let tops: [CGFloat]
    let heights: [CGFloat]
    /// How far the page can be scrolled.
    let end: CGFloat
    /// The height that is left free under the last row. With it the end is at the top of a row too.
    let roomAtEnd: CGFloat

    init(heights: [CGFloat], room: CGFloat) {
        var tops: [CGFloat] = [], bottom: CGFloat = 0
        for height in heights {
            tops.append(bottom)
            bottom += height + Self.gap
        }
        (self.tops, self.heights) = (tops, heights)
        // The first row from which all others fit is at the top at the end. A row higher than the room is alone there.
        end = tops.first { bottom - $0 <= room } ?? tops.last ?? 0
        roomAtEnd = bottom <= room ? 0 : max(0, room - (bottom - end))
    }

    /// The place to stop nearest to where a scroll would end.
    func stop(near offset: CGFloat) -> CGFloat { min(end, tops.min { abs($0 - offset) < abs($1 - offset) } ?? 0) }

    /// Where to scroll so that a row shows: not at all when it is on the first screen, otherwise with it at the top.
    func start(showing row: Int, room: CGFloat) -> CGFloat { inView(at: 0, room: room).contains(row) ? 0 : stop(near: tops[row]) }

    /// The rows whose pictures are whole or nearly so while the page is scrolled this far.
    func inView(at offset: CGFloat, room: CGFloat) -> Range<Int> {
        let rows = tops.indices.filter { tops[$0] > offset - 20 && tops[$0] + min(heights[$0], 150) <= offset + room + 1 }
        guard let first = rows.first, let last = rows.last else {
            // Between two rows higher than the room.
            let row = tops.lastIndex { $0 <= offset } ?? 0
            return row..<row + 1
        }
        return first..<last + 1
    }
}
