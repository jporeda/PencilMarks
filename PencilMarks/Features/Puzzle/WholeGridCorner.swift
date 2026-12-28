// Where the whole grid's buttons go: they fill all of the corner that the
// staircase of sections leaves empty. Pure maths.

import CoreGraphics

/// The buttons and the four arrows, as large as the empty corner. Each step
/// of the staircase has rows of buttons as wide as the step; the arrows are
/// at the bottom right, by the thumb. Where very long names leave the corner too
/// small, some buttons fill the other empty place, at the top left between the names.
struct WholeGridCorner: Equatable {
    /// In reading order, but for Names and Icons, which are where a tap on them moves them least.
    enum Control: CaseIterable {
        case names, icons, zoom, clues, matches, notes, highlight, tool
    }

    struct Slot: Equatable, Identifiable {
        let control: Control
        /// From the top left of the corner's `size`, or of the grid when it `isFirst`.
        let frame: CGRect
        var isFirst = false
        var id: Control { control }
    }

    /// The room the grid leaves.
    struct Room: Equatable {
        /// The size of a section, and how many are in the top row.
        var part: CGSize
        var columns: Int
        /// The room at the right of the grid.
        var beside: CGFloat = 0
        /// The empty place over the names at the side.
        var topLeft = CGSize.zero
    }

    /// In reading order.
    let slots: [Slot]
    let arrows: CGRect
    /// The box around everything, at the grid's bottom right.
    let size: CGSize

    /// The box around the buttons at the top left; zero when there are none.
    var firstSize: CGSize {
        slots.filter(\.isFirst).reduce(CGRect.zero) { $0.union($1.frame) }.size
    }

    static let between: CGFloat = 3
    /// The space between the buttons and the sections beside them.
    static let clear: CGFloat = 4
    private static let leastButton: CGFloat = 40
    /// A button is wide enough for its word at this width.
    private static let wide: CGFloat = 72
    /// Larger arrows take room that the buttons can use.
    private static let usualArrows: CGFloat = 112
    private static let leastArrows: CGFloat = 78
    /// How much smaller they can be on a narrow phone, rather than leave the corner.
    private static let narrow: CGFloat = 0.86

    /// The best arrangement, or nil when the buttons would be too small to hit or to read.
    ///
    /// `others` are the rooms with the other labels on. All of them get the same
    /// arrangement, with Names and Icons under the finger that tapped them, where there is one.
    init?(room: Room, others: [Room] = [], textScale: CGFloat) {
        guard room.columns > 1, room.part.width > 0, room.part.height > 0 else { return nil }
        let all = Arrangement.usual[room.columns - 1] ?? Arrangement.all(steps: room.columns - 1)
        let rooms = [room] + others
        // Well under the finger, then a little less so, then with smaller buttons, then not at all.
        let tries: [(margin: CGFloat?, size: CGFloat)] = [(9, 1), (4, 1), (9, Self.narrow), (4, Self.narrow), (0, 1), (0, Self.narrow),
                                                          (nil, 1), (nil, Self.narrow)]
        let found = tries.lazy.compactMap { margin, size in
            Self.best(of: all, in: rooms, scale: max(1, textScale) * size, margin: margin)
        }.first ?? Self.best(of: all, in: [room], scale: max(1, textScale) * Self.narrow, margin: nil)
            ?? Self.shared(in: room, scale: max(1, textScale) * Self.narrow)
        guard let found else { return nil }
        self = found
    }

    /// `labels` are the places of Names and Icons among the buttons, and `first` the buttons at the top left.
    private init(_ arrangement: Arrangement, in room: Room, labels: (Int, Int) = (0, 1), first: [Slot] = []) {
        let steps = room.columns - 1
        let size = CGSize(width: room.part.width * CGFloat(steps) + room.beside - Self.clear,
                          height: room.part.height * CGFloat(steps) - Self.clear)
        var frames: [CGRect] = []
        /// Rows of buttons that fill a box.
        func fill(_ box: CGRect, _ block: Block) {
            let width = (box.width + Self.between) / CGFloat(block.columns), height = (box.height + Self.between) / CGFloat(block.rows)
            for row in 0..<block.rows {
                for column in 0..<block.columns {
                    frames.append(CGRect(x: box.minX + width * CGFloat(column), y: box.minY + height * CGFloat(row),
                                         width: width - Self.between, height: height - Self.between))
                }
            }
        }
        if arrangement.isInColumns {
            // From the right. A column is a section wide, and one section higher than the one at its left.
            var right = size.width, pad = CGRect.zero
            for (index, block) in arrangement.steps.enumerated() {
                let left = size.width - (room.part.width * CGFloat(index + 1) + room.beside - Self.clear)
                let top = room.part.height * CGFloat(index)
                var box = CGRect(x: left, y: top, width: right - left, height: size.height - top)
                if index == 0 {
                    let height = (box.width * arrangement.arrows).rounded()
                    pad = CGRect(x: left, y: size.height - height, width: box.width, height: height)
                    box.size.height -= height + Self.between
                }
                fill(box, block)
                right = left - Self.between
            }
            arrows = pad
            slots = first + zip(Self.controls(labels: labels, without: first), frames).map { Slot(control: $0, frame: $1) }
            self.size = size
            return
        }
        // From the top step down. A step is a section high, and one section wider than the one over it.
        for step in 0..<steps {
            let width = room.part.width * CGFloat(step + 1) + room.beside - Self.clear
            let top = room.part.height * CGFloat(step)
            let box = CGRect(x: size.width - width, y: top, width: width, height: room.part.height - Self.clear)
            guard step == steps - 1 else {
                fill(box, arrangement.steps[step])
                continue
            }
            let above = CGFloat(arrangement.above.rows), row = (box.height + Self.between) / (above + CGFloat(arrangement.beside.rows))
            if arrangement.above.rows > 0 {
                fill(CGRect(x: box.minX, y: box.minY, width: width, height: row * above - Self.between), arrangement.above)
            }
            let low = CGRect(x: box.minX, y: box.minY + row * above, width: width, height: box.height - row * above)
            // The arrows, with columns of one width at their left, and one at their right for `hasEnd`.
            let left = CGFloat(arrangement.beside.columns), columns = left + (arrangement.hasEnd ? 1 : 0)
            let pad = columns == 0 ? width : (width * arrangement.arrows).rounded()
            let column = columns == 0 ? 0 : (width - pad) / columns
            if left > 0 {
                fill(CGRect(x: low.minX, y: low.minY, width: column * left - Self.between, height: low.height), arrangement.beside)
            }
            if arrangement.hasEnd {
                fill(CGRect(x: low.maxX - column + Self.between, y: low.minY, width: column - Self.between, height: low.height),
                     Block(rows: 2, columns: 1))
            }
            arrows = CGRect(x: low.minX + column * left, y: low.minY, width: pad, height: low.height)
            slots = first + zip(Self.controls(labels: labels, without: first), frames).map { Slot(control: $0, frame: $1) }
            self.size = size
            return
        }
        (slots, arrows, self.size) = ([], .zero, size)
    }

    /// The buttons in the order of their places, with Names and Icons at two of them.
    private static func controls(labels: (Int, Int), without first: [Slot]) -> [Control] {
        var controls = Control.allCases.filter { control in control != .names && control != .icons && !first.contains { $0.control == control } }
        controls.insert(.names, at: labels.0)
        controls.insert(.icons, at: labels.1)
        return controls
    }

    /// The arrangement whose worst room is the best. With a `margin`, a tap in the middle of Names or
    /// of Icons is at least that far inside the same button in every room.
    private static func best(of all: [Arrangement], in rooms: [Room], scale: CGFloat, margin: CGFloat?) -> WholeGridCorner? {
        var best: (score: CGFloat, corner: WholeGridCorner)?
        for arrangement in all {
            // Names and Icons right of the arrows are for when nowhere else stays put.
            let less: CGFloat = arrangement.hasEnd ? 12 : 0
            var worst = CGFloat.infinity, corners: [WholeGridCorner] = []
            for room in rooms {
                let corner = WholeGridCorner(arrangement, in: room)
                worst = min(worst, corner.score(scale: scale) - less)
                guard worst > best?.score ?? 0 else { break }
                corners.append(corner)
            }
            guard corners.count == rooms.count else { continue }
            if let margin {
                guard let labels = steadyPlaces(corners, margin: margin) else { continue }
                corners = rooms.map { WholeGridCorner(arrangement, in: $0, labels: labels) }
            }
            best = (worst, corners[0])
        }
        return best?.corner
    }

    /// Two places beside each other, or one over the other, each with its middle on the same button in every room.
    private static func steadyPlaces(_ corners: [WholeGridCorner], margin: CGFloat) -> (Int, Int)? {
        let places = corners.map { corner in corner.slots.map { $0.frame.offsetBy(dx: -corner.size.width, dy: -corner.size.height) } }
        let steady = places[0].indices.filter { index in
            let frames = places.map { $0[index] }
            return frames.allSatisfy { one in frames.allSatisfy { $0.insetBy(dx: margin, dy: margin).contains(CGPoint(x: one.midX, y: one.midY)) } }
        }
        for one in steady {
            for other in steady where other > one {
                let (first, second) = (places[0][one], places[0][other])
                let isBeside = abs(first.minY - second.minY) < 1 && abs(second.minX - first.maxX) <= between + 1
                let isUnder = abs(first.maxX - second.maxX) < 1 && abs(second.minY - first.maxY) <= clear + 1
                if isBeside || isUnder { return (one, other) }
            }
        }
        return nil
    }

    /// Some buttons at the top left, and the others with the arrows in the corner.
    private static func shared(in room: Room, scale: CGFloat) -> WholeGridCorner? {
        let place = CGSize(width: room.topLeft.width - clear, height: room.topLeft.height - clear)
        let movable = Control.allCases.filter { $0 != .names && $0 != .icons }
        var best: (score: CGFloat, corner: WholeGridCorner)?
        for block in Block.all where block.count <= movable.count {
            let width = (place.width + between) / CGFloat(block.columns), height = (place.height + between) / CGFloat(block.rows)
            guard min(width, height) - between >= leastButton * scale else { continue }
            let first = (0..<block.count).map { index in
                Slot(control: movable[index],
                     frame: CGRect(x: width * CGFloat(index % block.columns), y: height * CGFloat(index / block.columns),
                                   width: width - between, height: height - between), isFirst: true)
            }
            for arrangement in Arrangement.all(steps: room.columns - 1, count: Control.allCases.count - block.count) {
                let corner = WholeGridCorner(arrangement, in: room, first: first), score = corner.score(scale: scale)
                if score > best?.score ?? 0 { best = (score, corner) }
            }
        }
        return best?.corner
    }

    /// The place of a button, counted from the grid's bottom right, which stays where it is.
    func frameFromBottomRight(of control: Control) -> CGRect {
        slots.first { $0.control == control }?.frame.offsetBy(dx: -size.width, dy: -size.height) ?? .null
    }

    /// Higher is better; 0 when something is too small. Wide buttons have larger
    /// words, but only up to a point: and arrows only up to a thumb's reach. Buttons near a square and of
    /// one size look like a set.
    private func score(scale: CGFloat) -> CGFloat {
        let least = Self.leastButton * scale
        var narrowest = CGFloat.infinity, widest: CGFloat = 0, lowest = CGFloat.infinity, shape: CGFloat = 0
        var smallest = CGFloat.infinity, largest: CGFloat = 0
        for slot in slots {
            let size = slot.frame.size
            guard size.width >= least, size.height >= least else { return 0 }
            (narrowest, widest, lowest) = (min(narrowest, size.width), max(widest, size.width), min(lowest, size.height))
            shape += abs(log(size.width / size.height)) / CGFloat(slots.count)
            (smallest, largest) = (min(smallest, size.width * size.height), max(largest, size.width * size.height))
        }
        guard min(arrows.width, arrows.height) >= Self.leastArrows * min(1, scale) else { return 0 }
        let cross = abs(log(arrows.width / arrows.height))
        guard cross < 0.8 else { return 0 }
        return 100 + min(narrowest, 66) + min(lowest, 50) * 0.5 - max(0, widest - Self.wide) * 0.8
            - (max(0, arrows.width - Self.usualArrows) + max(0, arrows.height - Self.usualArrows)) * 0.3 - shape * 14 - log(largest / smallest) * 24 - cross * 14
    }
}

/// Rows of buttons of one size.
private struct Block {
    let rows: Int
    let columns: Int
    var count: Int { rows * columns }

    static let all = (1...5).flatMap { rows in (1...4).map { Block(rows: rows, columns: $0) } }.filter { $0.count <= 8 }
}

/// How many rows and columns of buttons each step has.
private struct Arrangement {
    /// The steps over the last one, from the top.
    var steps: [Block]
    /// In the last step: the full rows over the arrows, and the buttons at the left of them.
    var above: Block
    var beside: Block
    /// The arrows' part of the last step's width.
    var arrows: CGFloat
    /// Two buttons at the right of the arrows, one over the other.
    var hasEnd = false
    /// The blocks of `steps` are columns from the right instead: the first is over the arrows,
    /// at the bottom right, and `arrows` is their height as a part of the column's width.
    var isInColumns = false

    /// Every arrangement of all the buttons, for three to five categories.
    static let usual = Dictionary(uniqueKeysWithValues: (1...3).map { ($0, all(steps: $0)) })

    /// Every way to share out `count` buttons over a number of steps, leaving no step empty.
    static func all(steps: Int, count: Int = WholeGridCorner.Control.allCases.count) -> [Arrangement] {
        let blocks = Block.all
        func shares(_ steps: Int, _ left: Int) -> [[Block]] {
            guard steps > 0 else { return [[]] }
            return blocks.filter { $0.count < left }.flatMap { block in shares(steps - 1, left - block.count).map { [block] + $0 } }
        }
        let inColumns = steps < 2 ? [] : shares(steps - 1, count).flatMap { upper -> [Arrangement] in
            let left = count - upper.reduce(0) { $0 + $1.count }
            return blocks.filter { $0.count == left }.flatMap { last in
                [CGFloat(0.85), 1, 1.2].map {
                    Arrangement(steps: upper + [last], above: Block(rows: 0, columns: 0), beside: Block(rows: 0, columns: 0),
                                arrows: $0, isInColumns: true)
                }
            }
        }
        return inColumns + shares(steps - 1, count).flatMap { upper in
            let left = count - upper.reduce(0) { $0 + $1.count }
            return ([Block(rows: 0, columns: 0)] + blocks).flatMap { above in
                // Without buttons at their left, the arrows are as high as one to three rows.
                (blocks + (1...3).map { Block(rows: $0, columns: 0) }).flatMap { beside in
                    [false, true].flatMap { hasEnd -> [Arrangement] in
                        guard beside.count + above.count + (hasEnd ? 2 : 0) == left else { return [] }
                        let isWide = beside.columns == 0 && !hasEnd
                        return (isWide ? [1] : Array(stride(from: CGFloat(0.3), through: 0.7, by: 0.05))).map {
                            Arrangement(steps: upper, above: above, beside: beside, arrows: $0, hasEnd: hasEnd)
                        }
                    }
                }
            }
        }
    }
}
