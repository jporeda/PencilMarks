// How the puzzle screen shares out its height while the whole grid shows.
// Pure maths on measured words.

import CoreGraphics

/// The whole grid's sizes, with the same clue, status row and controls
/// around it as one section has.
struct WholeGridRoom: Equatable {
    /// Where Names and Icons are.
    enum Place: Equatable {
        /// With all the other buttons, in the corners the grid leaves empty. Nothing is under the grid.
        case all(WholeGridCorner)
        /// In that corner by themselves, side by side or one over the other.
        case corner, stackedCorner
        /// Under a grid that slides, or whose empty corner is too small.
        case strip
        /// Over the grid with Select and the arrows, at the largest text sizes.
        case row
    }

    var place: Place
    /// The size of each of the two buttons. In a row they share its width.
    var button: CGSize
    var grid: LabeledGridLayout
    /// The most room there is for the grid. The clue gets what the grid leaves.
    var most: CGSize

    /// The room added over the grid for the buttons at its top left.
    var above: CGFloat {
        guard case let .all(corner) = place else { return 0 }
        return corner.above(head: grid.head)
    }

    static let margin: CGFloat = 8
    static let between: CGFloat = 4
    /// The space between the buttons and the sections beside them.
    private static let clear: CGFloat = 4
    /// The row at the largest text sizes, as high as its cross of arrows.
    static let largeRow: CGFloat = 124

    init(request: PuzzleRoomRequest, room: PuzzleRoom, labels: WholeGridLabels) {
        let scale = request.textScale, gap = PuzzleRoom.gap
        let text = BoardFonts.measurer(size: 15 * PuzzleRoom.buttonScale(textScale: scale))
        let button = CGSize(width: (text.wordWidth("Names") + 12).rounded(.up),
                            height: max(44, (text.lineHeight + 25).rounded(.up)))
        let clueLine = BoardFonts.measurer(size: PuzzleRoom.cardClueSize(textScale: scale)).lineHeight
        let clue = room.form == .card ? 2 * clueLine + PuzzleRoom.cardButtons + 32
            : ClueBoxMetrics.least(line: BoardFonts.measurer(size: 17 * scale).lineHeight) + gap + room.statusRow
        let width = max(0, min(request.size.width, PuzzleRoom.widest) - Self.margin * 2)
        /// The room and the grid when the buttons take some height of their own.
        func sizes(buttons: CGFloat, controls: CGFloat? = nil, more: CGFloat = 0) -> (most: CGSize, grid: LabeledGridLayout) {
            let taken = gap * 3 + clue + (controls ?? room.controls) + (buttons > 0 ? buttons + gap : 0)
            let most = CGSize(width: width, height: max(0, request.size.height - taken + more))
            return (most, LabeledGridLayout(definition: request.definition, labels: labels, page: most, textScale: scale))
        }
        self.button = button
        if room.form == .card {
            place = .row
            (most, grid) = sizes(buttons: Self.largeRow)
            // On a small phone the clue keeps one line, and scrolls.
            if grid.view(in: most).height < grid.square * 3 { (most, grid) = sizes(buttons: Self.largeRow, more: clueLine) }
            return
        }
        let alone = sizes(buttons: 0, controls: 0)
        if Self.isWhole(alone.grid, in: alone.most),
           let corner = WholeGridCorner(
               room: Self.room(beside: alone.grid, in: alone.most),
               others: WholeGridLabels.allCases.filter { $0 != labels }.compactMap { other in
                   let grid = LabeledGridLayout(definition: request.definition, labels: other, page: alone.most, textScale: scale)
                   return Self.isWhole(grid, in: alone.most) ? Self.room(beside: grid, in: alone.most) : nil
               }, textScale: scale) {
            place = .all(corner)
            (most, grid) = alone
            return
        }
        let whole = sizes(buttons: 0)
        if let corner = Self.corner(of: whole.grid, in: whole.most, button: button) {
            place = corner
            (most, grid) = whole
        } else {
            place = .strip
            (most, grid) = sizes(buttons: button.height)
        }
    }

    /// The room that a grid wholly in view leaves for buttons.
    private static func room(beside grid: LabeledGridLayout, in most: CGSize) -> WholeGridCorner.Room {
        .init(part: grid.part, columns: grid.columns, beside: max(0, (most.width - grid.left - grid.squares) / 2),
              topLeft: CGSize(width: grid.left, height: grid.head), spare: max(0, most.height - grid.head - grid.squares))
    }

    /// Whether all of the grid is in view, so its empty corner stays put.
    private static func isWhole(_ grid: LabeledGridLayout, in most: CGSize) -> Bool {
        grid.view(in: most) == CGSize(width: grid.squares, height: grid.squares)
    }

    /// How the buttons fit beside the last row's only section, or nil when they don't.
    private static func corner(of grid: LabeledGridLayout, in most: CGSize, button: CGSize) -> Place? {
        guard isWhole(grid, in: most) else { return nil }
        let empty = CGSize(width: grid.part * CGFloat(grid.columns - 1) - clear, height: grid.part - clear)
        if grid.columns > 2 {
            return empty.width >= button.width * 2 + between && empty.height >= button.height ? .corner : nil
        }
        return empty.width >= button.width && empty.height >= button.height * 2 + between ? .stackedCorner : nil
    }
}
