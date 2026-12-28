// Which of the whole grid's buttons is in which place. Pure maths.

import CoreGraphics

extension WholeGridCorner.Control {
    /// The button that is in this place. The owner has moved most of them since the places were
    /// arranged. The two without one are empty, but what is beside them can grow over them.
    var held: Self? {
        switch self {
        case .clues: .tool
        case .tool: .clues
        case .matches: .undo
        case .undo: .matches
        case .notes: .highlight
        case .highlight: .labels
        case .labels: .notes
        case .zoom: .zoom
        case .category, .crossOut: nil
        }
    }
}

extension WholeGridCorner {
    /// The buttons that show, each in all of its place. What chooses the labels also fills the empty places beside it.
    static func buttons(in places: [Slot]) -> [Slot] {
        let empty = places.filter { $0.control.held == nil }.map(\.frame)
        return places.compactMap { place in
            place.control.held.map { Slot(control: $0, frame: $0 == .labels ? grown(place.frame, over: empty) : place.frame) }
        }
    }

    /// The largest rectangle made of a place and whole empty places that touch it, with the gaps between them.
    static func grown(_ place: CGRect, over empty: [CGRect]) -> CGRect {
        empty.enumerated().compactMap { index, next -> CGRect? in
            guard let both = joined(place, next) else { return nil }
            var rest = empty
            rest.remove(at: index)
            return grown(both, over: rest)
        }.max { $0.width * $0.height < $1.width * $1.height } ?? place
    }

    /// Two places side by side of one height, or over each other of one width, as one.
    private static func joined(_ one: CGRect, _ other: CGRect) -> CGRect? {
        func isSame(_ a: CGFloat, _ b: CGFloat) -> Bool { abs(a - b) < 0.5 }
        let isRow = isSame(one.minY, other.minY) && isSame(one.maxY, other.maxY)
        let isColumn = isSame(one.minX, other.minX) && isSame(one.maxX, other.maxX)
        guard isRow || isColumn else { return nil }
        let gap = isRow ? max(one.minX, other.minX) - min(one.maxX, other.maxX) : max(one.minY, other.minY) - min(one.maxY, other.maxY)
        return gap <= max(between, clear) + 0.5 ? one.union(other) : nil
    }
}
