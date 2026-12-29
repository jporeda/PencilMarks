// How the puzzle screen shares out its height while the whole grid shows.
// Pure maths on measured words.

import CoreGraphics

/// The whole grid's sizes. What happens is said over the clue box, so the
/// grid has the room of the status row too.
struct WholeGridRoom: Equatable {
    /// Where the buttons for what is beside the grid are.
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

    private init(place: Place, button: CGSize, grid: LabeledGridLayout, most: CGSize) {
        (self.place, self.button, self.grid, self.most) = (place, button, grid, most)
    }

    /// The room with each combination of labels. They are worked out together, since the buttons
    /// have one arrangement for as many of them as it fits.
    static func each(request: PuzzleRoomRequest, room: PuzzleRoom) -> [WholeGridLabels: WholeGridRoom] {
        let fitting = Fitting(request: request, room: room)
        let all = WholeGridLabels.combinations
        guard room.form != .card else { return Dictionary(uniqueKeysWithValues: all.map { ($0, fitting.card($0)) }) }
        let alone = fitting.most(buttons: 0, controls: 0)
        // An angle that was chosen is followed as far as each combination has room for it.
        if request.angles.side == nil { fitting.decideNames(height: alone.height) }
        // The largest sections first. Where the last ones leave too little for the buttons, those are under the grid.
        let grids = all.map { fitting.layout($0, height: alone.height) }.filter { isWhole($0, in: alone) }
            .sorted { $0.part.width * $0.part.height > $1.part.width * $1.part.height }
        let corners = WholeGridCorner.sharing(grids.map { Self.room(beside: $0, in: alone) }, textScale: request.textScale)
        var rooms: [WholeGridLabels: WholeGridRoom] = [:]
        for (grid, corner) in zip(grids, corners) {
            rooms[grid.labels] = WholeGridRoom(place: .all(corner), button: fitting.button, grid: grid, most: alone)
        }
        for labels in all where rooms[labels] == nil { rooms[labels] = fitting.under(labels, hasLabelsAtRight: !corners.isEmpty) }
        return rooms
    }

    /// The same room with names that lean by other angles, where the buttons are under a grid that slides and stay there.
    /// Nil where they don't. The room can be a little higher or lower when all of it is worked out.
    func leaning(for request: PuzzleRoomRequest) -> WholeGridRoom? {
        guard case .panel = place else { return nil }
        var room = self
        room.grid = LabeledGridLayout(definition: request.definition, labels: grid.labels, page: most, textScale: request.textScale,
                                      angles: request.angles, sideAngle: grid.sideLean?.degrees)
        return Self.isWhole(room.grid, in: most) ? nil : room
    }

    /// Works out the sizes for one puzzle.
    private final class Fitting {
        let request: PuzzleRoomRequest
        let room: PuzzleRoom
        let button: CGSize
        private let clueLine: CGFloat
        /// The least the clue needs.
        private let least: CGFloat
        private let width: CGFloat
        private var isCard: Bool { room.form == .card }

        init(request: PuzzleRoomRequest, room: PuzzleRoom) {
            let scale = request.textScale, text = BoardFonts.measurer(size: 15 * PuzzleRoom.buttonScale(textScale: scale))
            self.request = request
            self.room = room
            button = CGSize(width: (text.wordWidth("Names") + 12).rounded(.up), height: max(44, (text.lineHeight + 25).rounded(.up)))
            clueLine = BoardFonts.measurer(size: PuzzleRoom.cardClueSize(textScale: scale)).lineHeight
            least = room.form == .card ? 2 * clueLine + PuzzleRoom.cardButtons + 32
                : ClueBoxMetrics.least(line: BoardFonts.measurer(size: 17 * scale).lineHeight)
            width = max(0, min(request.size.width, PuzzleRoom.widest) - margin * 2)
        }

        /// How far the names at the side lean, whatever else is on. Nil until the grid's room is known.
        private var sideAngle: CGFloat?

        /// As far as they lean by themselves, or less where that makes it one angle with titles and icons too. A
        /// combination in which they could hardly lean doesn't count.
        func decideNames(height: CGFloat) {
            func degrees(_ labels: WholeGridLabels) -> CGFloat { layout(labels, height: height).sideLean?.degrees ?? 0 }
            let alone = degrees(.names)
            sideAngle = alone
            let others = WholeGridLabels.combinations.filter { $0.contains(.names) }.map(degrees).filter { $0 >= LabeledGridLayout.plainAngle }
            sideAngle = min(alone, others.min() ?? alone)
            known = [:]
        }

        func layout(_ labels: WholeGridLabels, height: CGFloat) -> LabeledGridLayout {
            LabeledGridLayout(definition: request.definition, labels: labels, page: CGSize(width: width, height: height), textScale: request.textScale,
                              angles: request.angles, sideAngle: sideAngle)
        }

        /// The rooms worked out so far, which take looking at every combination.
        private var known: [[CGFloat?]: CGSize] = [:]

        /// The most room for the grid when the buttons take some height of their own.
        func most(buttons: CGFloat, controls: CGFloat? = nil, more: CGFloat = 0) -> CGSize {
            let place = [buttons, controls, more]
            if let most = known[place] { return most }
            let most = measuredMost(buttons: buttons, controls: controls, more: more)
            known[place] = most
            return most
        }

        private func measuredMost(buttons: CGFloat, controls: CGFloat?, more: CGFloat) -> CGSize {
            let gap = PuzzleRoom.gap
            let taken = gap * (controls == 0 ? 2 : 3) + (controls ?? room.controls) + (buttons > 0 ? buttons + gap : 0)
            let free = max(0, request.size.height - taken + more)
            var clue = least
            if !isCard {
                // The largest clue whole, where the squares stay as high as they are wide.
                // The same with all labels, so that the box keeps its height.
                let grids = WholeGridLabels.combinations.map { layout($0, height: free - least) }
                let whole = grids.filter { $0.left + $0.squares.width <= width + 0.5 && $0.leastHeight <= free - least }
                let wanted = request.clue > 0 ? request.clue : ClueBoxMetrics.usual
                // A grid that slides anyway leaves the clue what it needs, up to a good third of the room.
                let most = whole.count == grids.count ? free : free * 0.36
                clue = max(least, min(wanted, most, free - (whole.map(\.leastHeight).max() ?? 0)))
            }
            return CGSize(width: width, height: max(0, free - clue))
        }

        /// The buttons under the grid, or for larger text in its corner or in a row.
        func under(_ labels: WholeGridLabels, hasLabelsAtRight: Bool) -> WholeGridRoom {
            func sized(_ place: Place, _ labels: WholeGridLabels, _ most: CGSize) -> WholeGridRoom {
                WholeGridRoom(place: place, button: button, grid: layout(labels, height: most.height), most: most)
            }
            if request.textScale <= 1.2, WholeGridPanel.fits(width: width) {
                return sized(.panel(WholeGridPanel(width: width, hasLabelsAtRight: hasLabelsAtRight)), labels,
                             most(buttons: 0, controls: WholeGridPanel.height))
            }
            // Larger text has no button for titles, so they always show.
            let labels = labels.union(.titles), whole = most(buttons: 0)
            if let place = corner(of: layout(labels, height: whole.height), in: whole, button: button) { return sized(place, labels, whole) }
            return sized(.strip, labels, most(buttons: button.height))
        }

        /// The largest text sizes, with the buttons over the grid.
        func card(_ labels: WholeGridLabels) -> WholeGridRoom {
            let labels = labels.union(.titles)
            var most = most(buttons: largeRow), grid = layout(labels, height: most.height)
            // On a small phone the clue keeps one line, and scrolls.
            if grid.view(in: most).height < grid.row * 3 {
                most = self.most(buttons: largeRow, more: clueLine)
                grid = layout(labels, height: most.height)
            }
            return WholeGridRoom(place: .row, button: button, grid: grid, most: most)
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
