// How the puzzle screen shares out its height while the whole grid shows.
// Pure maths on measured words.

import CoreGraphics

/// The whole grid's sizes. What happens is said over the clue box, so the
/// grid has the room of the status row too.
struct WholeGridRoom: Equatable {
    /// Where the buttons for names and icons are.
    enum Place: Equatable {
        /// With all the other buttons, filling the corner the grid leaves empty. Nothing is under the grid.
        case all(WholeGridCorner)
        /// In that corner by themselves, side by side or one over the other.
        case corner, stackedCorner
        /// With all the other buttons under a grid that slides, or whose empty corner is too small.
        case panel(WholeGridPanel)
        /// In a row of their own, for larger text than two rows of four have room for.
        case strip
        /// Over the grid with Zoom and the arrows, at the largest text sizes.
        case row
    }

    var place: Place
    /// The size of Names and Icons where they are two buttons. In a row they share its width.
    var button: CGSize
    var grid: LabeledGridLayout
    /// The most room there is for the grid. The clue gets what the grid leaves.
    var most: CGSize

    /// Larger text has arrows, and a Zoom that goes to the open section. Only there does it matter which that is.
    var hasArrows: Bool {
        switch place {
        case .all, .panel: false
        case .corner, .stackedCorner, .strip, .row: true
        }
    }

    static let margin: CGFloat = 8
    static let between: CGFloat = 4
    /// The space between the buttons and the sections beside them.
    private static let clear = WholeGridCorner.clear
    /// The row at the largest text sizes, as high as its cross of arrows.
    static let largeRow: CGFloat = 124

    init(request: PuzzleRoomRequest, room: PuzzleRoom, labels: WholeGridLabels) {
        let scale = request.textScale, gap = PuzzleRoom.gap
        let text = BoardFonts.measurer(size: 15 * PuzzleRoom.buttonScale(textScale: scale))
        let button = CGSize(width: (text.wordWidth("Names") + 12).rounded(.up),
                            height: max(44, (text.lineHeight + 25).rounded(.up)))
        let clueLine = BoardFonts.measurer(size: PuzzleRoom.cardClueSize(textScale: scale)).lineHeight
        let isCard = room.form == .card
        let least = isCard ? 2 * clueLine + PuzzleRoom.cardButtons + 32
            : ClueBoxMetrics.least(line: BoardFonts.measurer(size: 17 * scale).lineHeight)
        let width = max(0, min(request.size.width, PuzzleRoom.widest) - Self.margin * 2)
        func layout(_ labels: WholeGridLabels, height: CGFloat) -> LabeledGridLayout {
            LabeledGridLayout(definition: request.definition, labels: labels, page: CGSize(width: width, height: height), textScale: scale)
        }
        /// The room and the grid when the buttons take some height of their own.
        func sizes(buttons: CGFloat, controls: CGFloat? = nil, more: CGFloat = 0) -> (most: CGSize, grid: LabeledGridLayout) {
            let taken = gap * (controls == 0 ? 2 : 3) + (controls ?? room.controls) + (buttons > 0 ? buttons + gap : 0)
            let free = max(0, request.size.height - taken + more)
            var clue = least
            if !isCard {
                // The largest clue whole, where the squares stay as high as they are wide.
                // The same with all kinds of labels, so that the box keeps its height.
                let grids = WholeGridLabels.allCases.map { layout($0, height: free - least).leastHeight }.filter { $0 <= free - least }
                let wanted = request.clue > 0 ? request.clue : ClueBoxMetrics.usual
                if let highest = grids.max() {
                    clue = max(least, min(wanted, free - highest))
                } else {
                    // A grid that slides anyway leaves the clue what it needs, up to a good third of the room.
                    clue = max(least, min(wanted, free * 0.36))
                }
            }
            let most = CGSize(width: width, height: max(0, free - clue))
            return (most, layout(labels, height: most.height))
        }
        self.button = button
        if room.form == .card {
            place = .row
            (most, grid) = sizes(buttons: Self.largeRow)
            // On a small phone the clue keeps one line, and scrolls.
            if grid.view(in: most).height < grid.row * 3 { (most, grid) = sizes(buttons: Self.largeRow, more: clueLine) }
            return
        }
        let alone = sizes(buttons: 0, controls: 0)
        // The grid with each kind of labels, so that changing them moves no button.
        let rooms = WholeGridLabels.allCases.compactMap { kind -> (labels: WholeGridLabels, room: WholeGridCorner.Room)? in
            let grid = layout(kind, height: alone.most.height)
            return Self.isWhole(grid, in: alone.most) ? (kind, Self.room(beside: grid, in: alone.most)) : nil
        }
        func corner(with labels: WholeGridLabels) -> WholeGridCorner? {
            guard let own = rooms.first(where: { $0.labels == labels }) else { return nil }
            return WholeGridCorner(room: own.room, others: rooms.filter { $0.labels != labels }.map(\.room), textScale: scale)
        }
        if let corner = corner(with: labels) {
            place = .all(corner)
            (most, grid) = alone
            return
        }
        // With other labels the buttons can be in the corner, where the place named for them is at the bottom right.
        let isCornerUsed = WholeGridLabels.allCases.contains { $0 != labels && corner(with: $0) != nil }
        let whole = sizes(buttons: 0)
        if scale <= 1.2, WholeGridPanel.fits(width: width) {
            place = .panel(WholeGridPanel(width: width, hasLabelsAtRight: isCornerUsed))
            (most, grid) = sizes(buttons: 0, controls: WholeGridPanel.height)
        } else if let corner = Self.corner(of: whole.grid, in: whole.most, button: button) {
            place = corner
            (most, grid) = whole
        } else {
            place = .strip
            (most, grid) = sizes(buttons: button.height)
        }
    }

    /// The room that a grid wholly in view leaves for buttons.
    private static func room(beside grid: LabeledGridLayout, in most: CGSize) -> WholeGridCorner.Room {
        .init(part: grid.part, columns: grid.columns, beside: max(0, (most.width - grid.left - grid.squares.width) / 2))
    }

    /// Whether all of the grid is in view, so its empty corner stays put.
    private static func isWhole(_ grid: LabeledGridLayout, in most: CGSize) -> Bool {
        grid.view(in: most) == grid.squares
    }

    /// How the buttons fit beside the last row's only section, or nil when they don't.
    private static func corner(of grid: LabeledGridLayout, in most: CGSize, button: CGSize) -> Place? {
        guard isWhole(grid, in: most) else { return nil }
        let empty = CGSize(width: grid.part.width * CGFloat(grid.columns - 1) - clear, height: grid.part.height - clear)
        if grid.columns > 2 {
            return empty.width >= button.width * 2 + between && empty.height >= button.height ? .corner : nil
        }
        return empty.width >= button.width && empty.height >= button.height * 2 + between ? .stackedCorner : nil
    }
}
