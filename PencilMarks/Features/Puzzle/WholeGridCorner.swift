// Where the whole grid's buttons go: they share all of the corner that the
// staircase of sections leaves empty. Pure maths.

import CoreGraphics

/// The ten buttons and four arrows in the empty corner, each as large as can
/// be. Every step of the staircase is cut into rows of cells, and of all the
/// ways to get fourteen cells the one whose smallest is largest is taken. The grid
/// never gives way to them. The arrows are placed like those of a keyboard, at
/// the bottom right by the thumb.
struct WholeGridCorner: Equatable {
    enum Control: CaseIterable {
        case clues, matches, notes, category, highlight, crossOut, tool, zoom, icons, names
    }

    struct Slot: Equatable, Identifiable {
        let control: Control
        /// From the top left of the corner's `size`.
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

    /// How a step is cut: rows of one height, of which the lower can have one more cell.
    private struct Cut {
        var rows: Int
        var cells: Int

        func columns(in row: Int) -> Int { cells / rows + (row >= rows - cells % rows ? 1 : 0) }
        /// The arrows need two rows with the same three columns.
        var hasRoomForArrows: Bool { rows >= 2 && columns(in: rows - 1) >= 3 && columns(in: rows - 2) == columns(in: rows - 1) }
    }

    let slots: [Slot]
    let arrows: [SectionDirection: CGRect]
    /// The box around everything, at the grid's bottom right.
    let size: CGSize

    static let between: CGFloat = 3
    /// The space between the buttons and the sections beside them.
    static let clear: CGFloat = 4
    /// Where a button would be narrower or lower, they are all under the grid.
    private static let least: CGFloat = 30
    private static let cells = Control.allCases.count + SectionDirection.allCases.count

    /// Nil when the buttons would be too small to hit.
    ///
    /// `others` are the rooms with the other labels on. All of them get the same
    /// arrangement, so Names and Icons move as little as can be.
    init?(room: Room, others: [Room] = [], textScale: CGFloat) {
        let count = room.columns - 1
        guard (1...4).contains(count), room.part.width > 0, room.part.height > 0 else { return nil }
        let all = ([room] + others).map(Self.steps)
        guard let best = Self.arrangements(steps: count).max(by: { Self.smallest($0, in: all) < Self.smallest($1, in: all) }),
              Self.smallest(best, in: all) >= Self.least * max(1, textScale) else { return nil }
        let steps = Self.steps(room)
        size = CGSize(width: steps[count - 1].width, height: steps[count - 1].maxY)
        // The arrows, with Icons and Names at both sides of the upper one.
        let bottom = best[count - 1], low = bottom.rows - 1, right = bottom.columns(in: low) - 1
        func cell(_ row: Int, _ column: Int) -> CGRect { Self.cell(row: row, column: column, of: bottom, in: steps[count - 1]) }
        arrows = [.up: cell(low - 1, right - 1), .left: cell(low, right - 2), .down: cell(low, right - 1), .right: cell(low, right)]
        // The rest from the thumb upwards: row by row, each from the right.
        var free: [CGRect] = []
        for step in (0..<count).reversed() {
            for row in (0..<best[step].rows).reversed() {
                for column in (0..<best[step].columns(in: row)).reversed() where step < count - 1 || row < low - 1 || column < right - 2 {
                    free.append(Self.cell(row: row, column: column, of: best[step], in: steps[step]))
                }
            }
        }
        slots = [Slot(control: .names, frame: cell(low - 1, right)), Slot(control: .icons, frame: cell(low - 1, right - 2))]
            + zip([Control.tool, .zoom, .crossOut, .highlight, .category, .notes, .matches, .clues], free).map { Slot(control: $0, frame: $1) }
    }

    /// The boxes of the staircase's steps, from the top. Each is a section wider than the one over it.
    private static func steps(_ room: Room) -> [CGRect] {
        let part = room.part, count = room.columns - 1
        let width = part.width * CGFloat(count) + room.beside - clear
        return (0..<count).map { step in
            let own = part.width * CGFloat(step + 1) + room.beside - clear
            return CGRect(x: width - own, y: part.height * CGFloat(step), width: own, height: part.height - clear)
        }
    }

    /// Every way to cut the steps into as many cells as there are buttons. The
    /// lowest step has room for the arrows; one over it can stay empty.
    private static func arrangements(steps: Int) -> [[Cut]] {
        func cuts(_ step: Int, _ left: Int) -> [[Cut]] {
            if step < 0 { return left == 0 ? [[]] : [] }
            let isLowest = step == steps - 1
            var found: [[Cut]] = isLowest ? [] : cuts(step - 1, left).map { $0 + [Cut(rows: 0, cells: 0)] }
            for rows in 1...5 where rows <= left {
                for own in rows...left {
                    let cut = Cut(rows: rows, cells: own)
                    if own > rows * 6 || isLowest && !cut.hasRoomForArrows { continue }
                    found += cuts(step - 1, left - own).map { $0 + [cut] }
                }
            }
            return found
        }
        return cuts(steps - 1, cells)
    }

    /// The size of the smallest button, in the room that has the least for it: the
    /// side of a square as large as it is, but not much more than its shorter side.
    private static func smallest(_ cuts: [Cut], in rooms: [[CGRect]]) -> CGFloat {
        var least = CGFloat.infinity
        for steps in rooms {
            for (cut, step) in zip(cuts, steps) where cut.cells > 0 {
                let size = cell(row: cut.rows - 1, column: 0, of: cut, in: step).size
                least = min(least, (size.width * size.height).squareRoot(), min(size.width, size.height) * 1.2)
            }
        }
        return least
    }

    private static func cell(row: Int, column: Int, of cut: Cut, in step: CGRect) -> CGRect {
        let width = (step.width + between) / CGFloat(cut.columns(in: row)), height = (step.height + between) / CGFloat(cut.rows)
        return CGRect(x: step.minX + width * CGFloat(column), y: step.minY + height * CGFloat(row),
                      width: width - between, height: height - between)
    }

    /// The place of a button, counted from the grid's bottom right, which stays where it is.
    func frameFromBottomRight(of control: Control) -> CGRect {
        slots.first { $0.control == control }?.frame.offsetBy(dx: -size.width, dy: -size.height) ?? .null
    }
}
