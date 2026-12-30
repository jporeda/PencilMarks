// Where the whole grid's buttons go: they share all of the corner that the
// staircase of sections leaves empty. Pure maths.

import CoreGraphics

/// Zoom and nine smaller places in the empty corner, each as large as can
/// be. The lowest step of the staircase is cut into cells, of which Zoom takes a
/// block, and the steps over it into rows. Of all the ways to get nine cells
/// beside Zoom, the one whose smallest is largest is taken. The grid never
/// gives way to them.
///
/// The bottom right is the only place that stays under the finger when the
/// names change the size of the grid. `WholeGridPlaces.swift` says what is where.
struct WholeGridCorner: Equatable {
    /// The buttons, which also name the ten places: each by the button it is arranged for.
    enum Control: CaseIterable {
        case clues, matches, notes, category, highlight, crossOut, undo, tool, labels, zoom
    }

    struct Slot: Equatable, Identifiable {
        let control: Control
        /// From the top left of the box around all buttons.
        let frame: CGRect
        var id: Control { control }
    }

    /// The room the grid leaves.
    struct Room: Equatable {
        /// The size of a section, and how many are in the top row.
        var part: CGSize
        var columns: Int
        /// The room at the right of the grid.
        var beside: CGFloat = 0
    }

    /// All ten places.
    let slots: [Slot]
    /// The box around everything, at the grid's bottom right.
    let size: CGSize

    static let between: CGFloat = 3
    /// The space between the buttons and the sections beside them.
    static let clear: CGFloat = 4
    /// Where a button would be narrower or lower, they are all under the grid.
    private static let least: CGFloat = 30
    /// What a finger needs. Smaller buttons count for less.
    static let finger: CGFloat = 44
    /// Zoom is at least so many times as large as any other button.
    private static let zoomShare: CGFloat = 1.5

    /// The corners of a puzzle's grids with different labels, the one with the largest sections first. As many of
    /// them as it leaves large enough buttons share one arrangement, so the buttons move as little as can be.
    /// The others get none.
    static func sharing(_ rooms: [Room], textScale: CGFloat) -> [WholeGridCorner] {
        let rooms = rooms.prefix { (2...5).contains($0.columns) && $0.part.width > 0 && $0.part.height > 0 }
        for count in stride(from: rooms.count, to: 0, by: -1) {
            let all = rooms.prefix(count), steps = all.map(Self.steps)
            guard let best = best(in: steps, steps: steps[0].count) else { continue }
            let isLarge = steps.allSatisfy { step in
                cells(best, in: step).free.allSatisfy { min($0.width, $0.height) >= least * max(1, textScale) }
            }
            if isLarge { return all.map { WholeGridCorner($0, best) } }
        }
        return []
    }

    private init(_ room: Room, _ arrangement: Arrangement) {
        let steps = Self.steps(room), lowest = steps[steps.count - 1], cells = Self.cells(arrangement, in: steps)
        size = CGSize(width: lowest.width, height: lowest.maxY)
        slots = [Slot(control: .zoom, frame: cells.zoom)] + Self.placed(cells.free)
    }

    /// Gives each cell its button, from the thumb upwards. Undo is beside what taps do.
    private static func placed(_ cells: [CGRect]) -> [Slot] {
        guard cells.count == Control.allCases.count - 1 else { return [] }
        let tool = cells[1]
        var rest = Array(cells.dropFirst(2))
        let undo = rest.remove(at: rest.firstIndex { touches($0, tool) } ?? 0)
        return [Slot(control: .labels, frame: cells[0]), Slot(control: .tool, frame: tool), Slot(control: .undo, frame: undo)]
            + zip([Control.crossOut, .highlight, .category, .notes, .matches, .clues], rest).map { Slot(control: $0, frame: $1) }
    }

    /// Whether two cells are side by side or one over the other.
    static func touches(_ one: CGRect, _ other: CGRect) -> Bool {
        let shared = one.insetBy(dx: -between, dy: -between).intersection(other.insetBy(dx: -between, dy: -between))
        return !shared.isNull && max(shared.width, shared.height) > between * 2 + 1
    }
}

// MARK: - The arrangements

private extension WholeGridCorner {
    /// How a step over the lowest is cut: rows of one height, of which the lower can have one more cell.
    struct Cut {
        var rows: Int
        var cells: Int

        func columns(in row: Int) -> Int { cells / rows + (row >= rows - cells % rows ? 1 : 0) }
    }

    /// How the lowest step is cut: cells of one size, of which Zoom takes a block.
    struct Base {
        var rows: Int
        var columns: Int
        var zoomRows: Int
        var zoomColumns: Int
        /// Zoom fills the step's left side. Otherwise it is at the right, over the bottom row.
        var isZoomLeft = false

        var free: Int { rows * columns - zoomRows * zoomColumns }

        func isZoom(_ row: Int, _ column: Int) -> Bool {
            isZoomLeft ? column < zoomColumns
                : row < rows - 1 && row >= rows - 1 - zoomRows && column >= columns - zoomColumns
        }

        /// How much this shape is liked: Zoom over a row for the thumb, and of four cells or more,
        /// unless another makes the small buttons clearly larger.
        var liking: CGFloat { isZoomLeft ? 0.87 : zoomRows * zoomColumns < 4 ? 0.85 : 1 }
    }

    typealias Arrangement = (upper: [Cut], base: Base)

    /// The boxes of the staircase's steps, from the top. Each is a section wider than the one over it.
    static func steps(_ room: Room) -> [CGRect] {
        let part = room.part, count = room.columns - 1
        let width = part.width * CGFloat(count) + room.beside - clear
        return (0..<count).map { step in
            let own = part.width * CGFloat(step + 1) + room.beside - clear
            return CGRect(x: width - own, y: part.height * CGFloat(step), width: own, height: part.height - clear)
        }
    }

    /// The arrangement whose smallest button is largest, in the room that has the least for it.
    static func best(in rooms: [[CGRect]], steps: Int) -> Arrangement? {
        let small = Control.allCases.count - 1
        var best: (arrangement: Arrangement, score: CGFloat)?
        for base in bases where base.free <= small {
            // Without buttons above, only the lowest step counts: no arrangement with this one can be better.
            guard score(([], base), in: rooms.map { [$0[steps - 1]] }) > best?.score ?? 0 else { continue }
            for upper in cuts(steps - 2, small - base.free) {
                let score = score((upper, base), in: rooms)
                if score > best?.score ?? 0 { best = ((upper, base), score) }
            }
        }
        return best?.arrangement
    }

    /// Every way to cut the lowest step that leaves room beside Zoom for the thumb's
    /// buttons: three in the bottom row, or two at the right.
    static let bases: [Base] = (2...7).flatMap { rows in
        (3...7).flatMap { columns -> [Base] in
            var found: [Base] = []
            for zoomColumns in 2...columns {
                for zoomRows in 1..<rows where zoomRows * zoomColumns >= 3 {
                    found.append(Base(rows: rows, columns: columns, zoomRows: zoomRows, zoomColumns: zoomColumns))
                }
                if zoomColumns <= columns - 2 {
                    found.append(Base(rows: rows, columns: columns, zoomRows: rows, zoomColumns: zoomColumns, isZoomLeft: true))
                }
            }
            return found
        }
    }

    /// Every way to cut the steps from the top down to `step` into so many cells. One can stay empty.
    static func cuts(_ step: Int, _ left: Int) -> [[Cut]] {
        if step < 0 { return left == 0 ? [[]] : [] }
        var found = cuts(step - 1, left).map { $0 + [Cut(rows: 0, cells: 0)] }
        guard left > 0 else { return found }
        for rows in 1...min(5, left) {
            for own in rows...left where own <= rows * 6 {
                found += cuts(step - 1, left - own).map { $0 + [Cut(rows: rows, cells: own)] }
            }
        }
        return found
    }

    /// The size of the smallest button: the side of a square as large as it is, but not much
    /// more than its shorter side, and less for one too small for a finger. 0 where Zoom isn't clearly the largest.
    static func score(_ arrangement: Arrangement, in rooms: [[CGRect]]) -> CGFloat {
        var least = CGFloat.infinity
        for steps in rooms {
            let cells = cells(arrangement, in: steps), zoom = cells.zoom.width * cells.zoom.height
            for cell in cells.free {
                let area = cell.width * cell.height, side = min(cell.width, cell.height)
                guard side > 0, zoom >= area * zoomShare else { return 0 }
                least = min(least, min(area.squareRoot(), side * 1.2) * min(1, side / finger))
            }
        }
        return least * arrangement.base.liking
    }

    /// Zoom's block and the other cells, those from the thumb upwards: row by row, each from the right.
    static func cells(_ arrangement: Arrangement, in steps: [CGRect]) -> (zoom: CGRect, free: [CGRect]) {
        let base = arrangement.base
        var zoom = CGRect.null, free: [CGRect] = []
        for row in (0..<base.rows).reversed() {
            for column in (0..<base.columns).reversed() {
                let frame = cell(row: row, column: column, rows: base.rows, columns: base.columns, in: steps[steps.count - 1])
                if base.isZoom(row, column) { zoom = zoom.union(frame) } else { free.append(frame) }
            }
        }
        for (cut, step) in zip(arrangement.upper, steps).reversed() {
            for row in (0..<cut.rows).reversed() {
                let columns = cut.columns(in: row)
                free += (0..<columns).reversed().map { cell(row: row, column: $0, rows: cut.rows, columns: columns, in: step) }
            }
        }
        return (zoom, free)
    }

    static func cell(row: Int, column: Int, rows: Int, columns: Int, in step: CGRect) -> CGRect {
        let width = (step.width + between) / CGFloat(columns), height = (step.height + between) / CGFloat(rows)
        return CGRect(x: step.minX + width * CGFloat(column), y: step.minY + height * CGFloat(row),
                      width: width - between, height: height - between)
    }
}
