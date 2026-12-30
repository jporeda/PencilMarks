// Which of the whole grid's buttons is in which place. Pure maths.

import CoreGraphics

extension WholeGridCorner.Control {
    /// The button that has this place for itself. The owner has moved most of them since the places were arranged.
    /// Zoom's place is shared by the three buttons whose places Zoom has, and the other places are free to grow over.
    var held: Self? {
        switch self {
        case .tool: .clues
        case .undo: .matches
        case .labels: .notes
        case .highlight: .labels
        case .clues, .matches, .notes, .zoom, .category, .crossOut: nil
        }
    }
}

extension WholeGridCorner {
    /// The places Zoom is made of. They were those of what taps do, Undo and Highlight.
    private static let ofZoom: [Control] = [.clues, .matches, .notes]

    /// The buttons that show, each in all of its place.
    static func buttons(in places: [Slot]) -> [Slot] {
        let frames = Dictionary(uniqueKeysWithValues: places.map { ($0.control, $0.frame) })
        guard let shared = frames[.zoom], let choice = frames[.highlight] else { return [] }
        let freed = ofZoom.compactMap { frames[$0] }, empty = [Control.category, .crossOut].compactMap { frames[$0] }
        // What chooses the labels has the empty places beside it first. Zoom takes all three of its places with the empty
        // ones beside them, or two of the three where they make no rectangle. What it leaves goes to the labels too.
        let labels = grown(choice, over: empty)
        let zoom = largest(of: freed + empty.filter { !holds(labels, $0) }) { rectangle in freed.allSatisfy { holds(rectangle, $0) } }
            // Neighbors first, as the outer two only sometimes line up: Zoom stays put when the labels change.
            ?? pair(freed, 0, 1) ?? pair(freed, 1, 2) ?? pair(freed, 0, 2) ?? freed.first ?? shared
        let rest = (freed + empty).filter { !holds(zoom, $0) && !holds(labels, $0) }
        return places.compactMap { place in
            place.control.held.map { Slot(control: $0, frame: $0 == .labels ? grown(labels, over: rest) : place.frame) }
        } + [Slot(control: .zoom, frame: zoom)] + sharing(shared)
    }

    /// Two of the places as one, where they make a rectangle.
    private static func pair(_ places: [CGRect], _ one: Int, _ other: Int) -> CGRect? {
        max(one, other) < places.count ? joined(places[one], places[other]) : nil
    }

    /// What taps do, Undo and Highlight in one frame: side by side where each is wide enough for a finger, or
    /// else two over the one with the longest word.
    static func sharing(_ frame: CGRect) -> [Slot] {
        let third = (frame.width - between * 2) / 3, half = CGSize(width: (frame.width - between) / 2, height: (frame.height - between) / 2)
        if third >= finger || third >= min(half.width, half.height) {
            return [Control.tool, .undo, .highlight].enumerated().map { index, control in
                Slot(control: control, frame: CGRect(x: frame.minX + (third + between) * CGFloat(index), y: frame.minY, width: third, height: frame.height))
            }
        }
        return [Slot(control: .undo, frame: CGRect(origin: frame.origin, size: half)),
                Slot(control: .highlight, frame: CGRect(origin: CGPoint(x: frame.minX + half.width + between, y: frame.minY), size: half)),
                Slot(control: .tool, frame: CGRect(x: frame.minX, y: frame.minY + half.height + between, width: frame.width, height: half.height))]
    }

    /// The largest rectangle that whole places make with the gaps between them, of those that are wanted.
    static func largest(of places: [CGRect], where isWanted: (CGRect) -> Bool) -> CGRect? {
        var found = places, next = 0
        // Every rectangle is joined with all before it, until there are no new ones.
        while next < found.count {
            for other in found[..<next] {
                if let both = joined(found[next], other), !found.contains(where: { holds($0, both) && holds(both, $0) }) { found.append(both) }
            }
            next += 1
        }
        return found.filter(isWanted).max { $0.width * $0.height < $1.width * $1.height }
    }

    private static func holds(_ frame: CGRect, _ place: CGRect) -> Bool { frame.insetBy(dx: -0.5, dy: -0.5).contains(place) }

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
        return gap >= -0.5 && gap <= max(between, clear) + 0.5 ? one.union(other) : nil
    }
}
