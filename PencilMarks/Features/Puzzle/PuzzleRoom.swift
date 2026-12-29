// How the puzzle screen shares out its height, and in which of
// its two forms.
// Pure maths on measured words.

import CoreGraphics
import Foundation

/// What the puzzle screen has to fit into.
struct PuzzleRoomRequest: Equatable {
    var definition: GridDefinition
    /// The room under the title bar and above the screen's bottom edge.
    var size: CGSize
    /// At the largest text sizes, whether icons show where there is room. Otherwise they always do.
    var hasIcons: Bool
    /// How much larger than usual the person's text is; 1 is usual.
    var textScale: CGFloat
    /// The accessibility text sizes, which have a form of their own.
    var isLargestText: Bool
    /// The height of the box that shows the largest clue whole; 0 without clues.
    var clue: CGFloat = 0
    /// One section shows icons in place of its names. The largest text sizes always have names.
    var showsOnlyIcons = false
    /// One section shows its two categories' names at its edges.
    var showsTitles = false
    /// How the names at both edges lean.
    var angles = NameAngles.best
}

/// The form and sizes of the puzzle screen.
struct PuzzleRoom: Equatable {
    enum Form {
        /// A box with one clue, and the panel of buttons and arrows.
        case usual
        /// The largest text: one clue on a card, with previous, next and More.
        case card
    }

    var form: Form
    var board: BoardLayout
    /// The whole grid is played at once, so there are no sections to choose.
    var isWholeGrid: Bool
    /// The bar with the section's name; 0 for a whole grid.
    var sectionBar: CGFloat
    /// The size of the section's name.
    var sectionFont: CGFloat
    /// The buttons at the bottom, and the arrows' width too.
    var controls: CGFloat

    /// The widest the screen's one column gets.
    static let widest: CGFloat = 600
    static let gap: CGFloat = 4
    /// The bottom bar and the card's fixed parts at the largest text.
    static let largeControls: CGFloat = 88
    static let cardButtons: CGFloat = 56
    static let largestClue: CGFloat = 40

    /// Works out the form and sizes. `measurer` measures bold words at a size.
    static func fit(_ request: PuzzleRoomRequest,
                    measurer: @escaping (CGFloat) -> BoardTextMeasurer) -> PuzzleRoom {
        Upright(request, measurer: measurer).leaning(request.angles)
    }

    /// The form and sizes with names that don't lean, which are the same for every angle.
    struct Upright {
        /// Without its angles.
        let request: PuzzleRoomRequest
        let room: PuzzleRoom
        private let fitting: RoomFitting

        init(_ request: PuzzleRoomRequest, measurer: @escaping (CGFloat) -> BoardTextMeasurer) {
            var upright = request
            upright.angles = .best
            var fitting = RoomFitting(request: upright, measurer: measurer)
            fitting.request.size.width = min(request.size.width, PuzzleRoom.widest)
            (self.request, self.fitting, room) = (upright, fitting, PuzzleRoom.upright(fitting))
        }

        func leaning(_ angles: NameAngles) -> PuzzleRoom {
            guard request.isLargestText || !request.showsOnlyIcons else { return room }
            var room = room, fitting = fitting
            fitting.request.angles = angles
            room.board = fitting.leaning(room.board, hasCorner: !request.isLargestText)
            return room
        }
    }

    private static func upright(_ fitting: RoomFitting) -> PuzzleRoom {
        let request = fitting.request
        guard !request.isLargestText else { return fitting.room() }
        // Titles going on or off move nothing around the grid.
        var titled = fitting
        titled.request.showsTitles = true
        var room = titled.room()
        // The grid takes the height that the largest clue doesn't need.
        let clue = fitting.wholeClue
        let taken = gap * (room.isWholeGrid ? 3 : 4) + room.sectionBar + room.board.size.height + room.controls + clue
        let height = room.board.size.height + (request.size.height - taken).rounded(.down)
        if !request.showsTitles, !room.isWholeGrid, room.board.headTitleHeight > 0 { room.board = titled.untitled(height: room.board.size.height) }
        room.board = room.board.filling(height, definition: request.definition)
        if request.showsOnlyIcons { room.board = room.board.withOnlyIcons(definition: request.definition, width: request.size.width) }
        return room
    }

    /// The size of the clue's words on the card.
    static func cardClueSize(textScale: CGFloat) -> CGFloat { min(largestClue, 20 * textScale) }
    /// How much the words of buttons and rows grow; more doesn't fit side by side.
    static func buttonScale(textScale: CGFloat) -> CGFloat { min(1.35, max(1, textScale)) }
}

/// The section bar's height, and the size its names are written in.
private struct SectionBarSize {
    var height: CGFloat
    var font: CGFloat
}

/// The steps of `PuzzleRoom.fit`.
private struct RoomFitting {
    var request: PuzzleRoomRequest
    let measurer: (CGFloat) -> BoardTextMeasurer
    /// Lower bars and a lower clue box, for when that saves the squares from scrolling.
    var isTight = false
    /// Rows a little lower and names a little smaller too, where the icons would otherwise make the squares scroll.
    var isLow = false
    /// Less room for the clue than its largest needs, for when that would make the squares scroll.
    var lessClue: CGFloat?

    func room() -> PuzzleRoom {
        let usual = sections()
        if usual.board.scrollsDown, lessClue == nil, wantedClue > leastClue {
            // As much for the clue as leaves every square in view, down to two lines.
            var less = self
            for clue in stride(from: wantedClue - 6, through: leastClue, by: -6) {
                less.lessClue = clue
                let room = less.sections()
                if !room.board.scrollsDown { return room }
            }
            less.lessClue = leastClue
            return less.room()
        }
        guard usual.board.scrollsDown, !request.isLargestText, !isLow else { return usual }
        var next = self
        if isTight { next.isLow = true } else { next.isTight = true }
        let room = next.room()
        return isTight && room.board.scrollsDown ? usual : room
    }

    /// The section without its titles in a grid of a certain height.
    func untitled(height: CGFloat) -> BoardLayout {
        var plain = self
        plain.request.showsTitles = false
        var board = plain.board(.usual, sectionBar: 0, isWhole: false)
        board.height = height
        let layout = BoardLayout.section(board)
        guard layout.scrollsDown, !isLow else { return layout }
        // The titled one may have fit only with low rows.
        plain.isLow = true
        return plain.untitled(height: height)
    }

    /// The grid with its names leaning as far as there is room, clear of the corner that the Names button is in.
    func leaning(_ board: BoardLayout, hasCorner: Bool) -> BoardLayout {
        let level = leaningTop(board, hasCorner: hasCorner), asked = request.angles.side
        var best: BoardLayout?
        for choice in BoardLayout.sideChoices(asked ?? NameLean.bestAtSide) {
            // The largest angle there is room for; two lines only where they give wider squares.
            if let best, best.sideLean?.degrees != choice.degrees { break }
            guard let side = board.leaningSide(choice, isAsked: asked != nil, definition: request.definition, width: request.size.width, measurer: measurer),
                  side.geometry.square.width > best?.geometry.square.width ?? 0 else { continue }
            let both = leaningTop(side, hasCorner: hasCorner)
            // The names on top lean as far as beside level ones, and those at the side stay under them.
            let top = both.lean?.degrees ?? 0
            guard top >= level.lean?.degrees ?? 0, top + choice.degrees <= 90,
                  asked != nil || both.geometry.square.height >= level.geometry.square.height else { continue }
            guard hasCorner ? leavesCorner(both, overhang: both.lean?.overhang ?? 0, top: both.top) : both.sideLean?.overhang ?? 0 <= both.top else { continue }
            best = both
        }
        return best ?? level
    }

    private func leaningTop(_ board: BoardLayout, hasCorner: Bool) -> BoardLayout {
        board.leaning(request.angles.top ?? NameLean.bestAtTop, definition: request.definition,
                      measurer: measurer) { overhang, height in
            guard hasCorner else { return overhang <= board.left }
            return leavesCorner(board, overhang: overhang, top: board.headTitleHeight + height + board.icons.top)
        }
    }

    /// Whether names that reach so far to the left over a grid's corner leave the free part of it alone.
    private func leavesCorner(_ board: BoardLayout, overhang: CGFloat, top: CGFloat) -> Bool {
        let corner = board.freeCorner, start = (request.size.width - board.size.width) / 2
        return start + board.left - overhang >= corner.width && top - (board.sideLean?.overhang ?? 0) >= corner.height
    }

    private func sections() -> PuzzleRoom {
        let form: PuzzleRoom.Form = request.isLargestText ? .card : .usual
        // The smallest puzzles are played whole wherever that fits.
        if let board = BoardLayout.wholeGrid(board(form, sectionBar: 0, isWhole: true)) {
            return room(form, board, isWhole: true, bar: SectionBarSize(height: 0, font: 0))
        }
        let least = sectionBar
        let board = BoardLayout.section(board(form, sectionBar: least.height, isWhole: false))
        return room(form, board, isWhole: false, bar: form == .card ? least : stretched(least, beside: board))
    }

    private func room(_ form: PuzzleRoom.Form, _ board: BoardLayout, isWhole: Bool, bar: SectionBarSize) -> PuzzleRoom {
        PuzzleRoom(form: form, board: board, isWholeGrid: isWhole, sectionBar: bar.height, sectionFont: bar.font,
                   controls: controls)
    }

    private func board(_ form: PuzzleRoom.Form, sectionBar: CGFloat, isWhole: Bool) -> BoardRequest {
        let definition = request.definition
        let first = definition.blocks.first ?? GridBlock(rowCategory: 0, columnCategory: 1)
        let above = sectionBar > 0 ? sectionBar + PuzzleRoom.gap : 0
        return BoardRequest(
            definition: definition,
            rows: isWhole ? definition.rowCategories : [first.rowCategory],
            columns: isWhole ? definition.columnCategories : [first.columnCategory],
            width: request.size.width, height: request.size.height - above - others(form),
            hasIcons: request.hasIcons, needsIcons: !request.isLargestText, lowestRow: lowestRow, smallestName: isLow ? 12 : 13, showsTitles: request.showsTitles && !isWhole && form == .usual, textScale: request.textScale, measurer: measurer)
    }

    private var lowestRow: CGFloat {
        BoardLayout.smallestSquare.height - (isLow ? BoardLayout.iconBand / CGFloat(request.definition.itemCount) : 0)
    }

    /// The section bar at twice its least height, or as much of that as is
    /// free once the largest clue is whole and the squares are as high as wide.
    private func stretched(_ least: SectionBarSize, beside board: BoardLayout) -> SectionBarSize {
        let free = request.size.height - PuzzleRoom.gap * 4 - least.height - board.size.height - controls - wholeClue
        let square = board.geometry.square
        let forSquares = max(0, square.width - square.height) * CGFloat(request.definition.itemCount)
        let height = least.height + min(least.height, max(0, free - forSquares))
        let width = request.size.width - SectionBarMetrics.around(bar: height) - SectionBarMetrics.button
        let names = request.definition.blocks.map(request.definition.sectionName)
        // As large as fits without breaking a word. The picture grows with the bar and takes from the
        // name's width, so the name may have to be smaller than in the least bar.
        let larger = [24, 22, 20, 17, 15].map { $0 * buttonScale }.filter { $0 > least.font }
        let smaller = stride(from: least.font, through: SectionBarMetrics.leastFont, by: -1)
        let size = (larger + smaller).first { size in
            let text = measurer(size)
            return names.allSatisfy { name in
                BoardTextFitting.words(of: name).allSatisfy { text.wordWidth($0) <= width }
                    && CGFloat(BoardTextFitting.lineCount(of: name, width: width, text: text)) * text.lineHeight + 8 <= height
            }
        }
        guard let size else { return least }
        return SectionBarSize(height: height.rounded(.down), font: size)
    }

    /// The room that shows the largest clue whole, but no more than squares are made smaller for.
    private var wantedClue: CGFloat { min(wholeClue, ClueBoxMetrics.most) }

    /// The room that shows the largest clue whole.
    var wholeClue: CGFloat { max(request.clue > 0 ? request.clue : ClueBoxMetrics.usual, leastClue) }

    /// The least height of everything but the section bar and the grid.
    private func others(_ form: PuzzleRoom.Form) -> CGFloat {
        let gap = PuzzleRoom.gap
        switch form {
        case .usual:
            return gap * 3 + (isTight ? leastClue : max(leastClue, lessClue ?? wantedClue)) + controls
        case .card:
            let lines = 2 * measurer(PuzzleRoom.cardClueSize(textScale: request.textScale)).lineHeight
            return gap * 3 + lines + PuzzleRoom.cardButtons + 32 + controls
        }
    }

    private var buttonScale: CGFloat { PuzzleRoom.buttonScale(textScale: request.textScale) }

    var leastClue: CGFloat { ClueBoxMetrics.least(line: measurer(17 * request.textScale).lineHeight) }

    /// Two rows of a symbol over a word, or one large row.
    private var controls: CGFloat {
        if request.isLargestText { return PuzzleRoom.largeControls }
        let row = max(44, measurer(15 * buttonScale).lineHeight + (isTight ? 25 : 32))
        return (row * 2 + ControlPanelMetrics.gap).rounded(.up)
    }

    /// The same for every section, so the grid stays where it is.
    private var sectionBar: SectionBarSize {
        let definition = request.definition
        let names = definition.blocks.map(definition.sectionName)
        func lines(_ size: CGFloat, _ width: CGFloat) -> Int {
            names.map { BoardTextFitting.lineCount(of: $0, width: width, text: measurer(size)) }.max() ?? 1
        }
        if request.isLargestText {
            let width = request.size.width - SectionBarMetrics.largeAround
            let size = [24, 22, 20, 17].first { lines($0, width) <= 2 } ?? 17
            return SectionBarSize(height: max(60, CGFloat(lines(size, width)) * measurer(size).lineHeight + 16), font: size)
        }
        let usual = 17 * buttonScale
        let width = request.size.width - SectionBarMetrics.around(bar: isTight ? 32 : 44)
        // A little smaller when that keeps every name on one line.
        let size = [usual, 20, 17, 15].first { $0 <= usual && lines($0, width) == 1 } ?? min(usual, 17)
        let words = CGFloat(lines(size, width)) * measurer(size).lineHeight
        let height = max(isTight ? 32 : 44, (words + (isTight ? 8 : 14)).rounded(.up))
        // The button takes its room from the name and never from the grid: the bar is as high as without it.
        let beside = request.size.width - SectionBarMetrics.around(bar: height) - SectionBarMetrics.button
        let fitting = stride(from: size, through: SectionBarMetrics.leastFont, by: -1).first { size in
            let text = measurer(size)
            return names.flatMap(BoardTextFitting.words).allSatisfy { text.wordWidth($0) <= beside }
                && CGFloat(lines(size, beside)) * text.lineHeight + 2 <= height
        }
        return SectionBarSize(height: height, font: fitting ?? SectionBarMetrics.leastFont)
    }
}

/// The widths in the section bar, for drawing it and for measuring its names.
enum SectionBarMetrics {
    static let gap: CGFloat = 8
    static let padding: CGFloat = 12
    /// The width of Zoom Out at the right of the name, as high as the bar. It is what the name gives up for it.
    static let button: CGFloat = 84
    /// The space between the two, a part of the padding after the name.
    static let beforeButton: CGFloat = 4
    /// The smallest a section's name gets.
    static let leastFont: CGFloat = 11
    /// The "Zoom Out" button at the largest text sizes.
    static let largeButton: CGFloat = 138

    /// The width and height of the small picture in a bar this high.
    static func picture(bar: CGFloat) -> CGFloat { bar - 8 }
    /// Everything beside the name: margins and picture.
    static func around(bar: CGFloat) -> CGFloat { gap * 2 + padding * 3 + picture(bar: bar) }
    /// The same at the largest text sizes, which have no picture.
    static var largeAround: CGFloat { gap * 2 + gap + largeButton + padding * 2 }
}
