// How the puzzle screen shares out its height, and which of its three
// forms fits. Chosen by the room there is, never by the puzzle's size.
// Pure maths on measured words.

import CoreGraphics
import Foundation

/// What the puzzle screen has to fit into.
struct PuzzleRoomRequest: Equatable {
    var definition: GridDefinition
    /// The room under the title bar and above the screen's bottom edge.
    var size: CGSize
    var hasIcons: Bool
    /// How much larger than usual the person's text is; 1 is usual.
    var textScale: CGFloat
    /// The accessibility text sizes, which have a form of their own.
    var isLargestText: Bool
}

/// The form and sizes of the puzzle screen.
struct PuzzleRoom: Equatable {
    enum Form {
        /// Tabs with the list of clues under the grid.
        case list
        /// One row of buttons and one clue.
        case short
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
    /// The least the status row takes, so a longer message rarely moves anything.
    var statusRow: CGFloat
    /// The bar with Undo, Redo and the marking tools.
    var markBar: CGFloat

    /// The widest the screen's one column gets.
    static let widest: CGFloat = 600
    static let gap: CGFloat = 4
    /// The height of the tabs, and of the row of buttons above the clues.
    static let row: CGFloat = 44
    /// The list of clues needs this much, or the short form is used.
    static let leastList: CGFloat = 120
    /// The bottom bar and the card's fixed parts at the largest text.
    static let largeMarkBar: CGFloat = 88
    static let cardButtons: CGFloat = 56
    static let largestClue: CGFloat = 40

    /// Works out the form and sizes. `measurer` measures bold words at a size.
    static func fit(_ request: PuzzleRoomRequest,
                    measurer: @escaping (CGFloat) -> BoardTextMeasurer) -> PuzzleRoom {
        var fitting = RoomFitting(request: request, measurer: measurer)
        fitting.request.size.width = min(request.size.width, widest)
        return fitting.room()
    }

    /// The size of the clue's words on the card.
    static func cardClueSize(textScale: CGFloat) -> CGFloat { min(largestClue, 20 * textScale) }
    /// How much the words of buttons and rows grow; more doesn't fit side by side.
    static func buttonScale(textScale: CGFloat) -> CGFloat { min(1.35, max(1, textScale)) }
}

/// The steps of `PuzzleRoom.fit`.
private struct RoomFitting {
    var request: PuzzleRoomRequest
    let measurer: (CGFloat) -> BoardTextMeasurer
    /// Slightly lower bars, for when that saves the squares from scrolling.
    var isTight = false

    func room() -> PuzzleRoom {
        let usual = sections()
        guard usual.board.scrollsDown, !isTight, !request.isLargestText else { return usual }
        var tight = self
        tight.isTight = true
        return tight.room()
    }

    private func sections() -> PuzzleRoom {
        let forms: [PuzzleRoom.Form] = request.isLargestText ? [.card] : [.list, .short]
        // The smallest puzzles are played whole wherever that fits.
        for form in forms {
            if let board = BoardLayout.wholeGrid(board(form, sectionBar: 0, isWhole: true)) {
                return room(form, board, isWhole: true, bar: (0, 0))
            }
        }
        let bar = sectionBar()
        let sections = forms.map { form in
            room(form, BoardLayout.section(board(form, sectionBar: bar.height, isWhole: false)), isWhole: false, bar: bar)
        }
        return sections.first { !$0.board.scrollsDown } ?? sections[sections.count - 1]
    }

    private func room(_ form: PuzzleRoom.Form, _ board: BoardLayout, isWhole: Bool,
                      bar: (height: CGFloat, font: CGFloat)) -> PuzzleRoom {
        PuzzleRoom(form: form, board: board, isWholeGrid: isWhole, sectionBar: bar.height, sectionFont: bar.font,
                   statusRow: statusRow, markBar: markBar)
    }

    private func board(_ form: PuzzleRoom.Form, sectionBar: CGFloat, isWhole: Bool) -> BoardRequest {
        let definition = request.definition
        let first = definition.blocks.first ?? GridBlock(rowCategory: 0, columnCategory: 1)
        let above = sectionBar > 0 ? sectionBar + PuzzleRoom.gap : 0
        return BoardRequest(
            definition: definition,
            rows: isWhole ? definition.rowCategories : [first.rowCategory],
            columns: isWhole ? definition.columnCategories : [first.columnCategory],
            width: request.size.width, height: request.size.height - above - below(form),
            hasIcons: request.hasIcons, textScale: request.textScale, measurer: measurer)
    }

    /// The least height everything under the grid needs.
    private func below(_ form: PuzzleRoom.Form) -> CGFloat {
        let gap = PuzzleRoom.gap
        let bars = statusRow + markBar + gap * 3
        switch form {
        case .list:
            return gap * 2 + PuzzleRoom.row * 2 + PuzzleRoom.leastList + bars
        case .short:
            return gap * 2 + PuzzleRoom.row + shortClue + bars
        case .card:
            let lines = 2 * measurer(PuzzleRoom.cardClueSize(textScale: request.textScale)).lineHeight
            return gap * 3 + lines + PuzzleRoom.cardButtons + 32 + markBar
        }
    }

    private var buttonScale: CGFloat { PuzzleRoom.buttonScale(textScale: request.textScale) }

    /// Two lines of the clue being read.
    private var shortClue: CGFloat { 2 * measurer(20 * min(1.35, request.textScale)).lineHeight + 12 }

    /// Two lines of words, or one button.
    private var statusRow: CGFloat {
        max(isTight ? 44 : 48, (2 * measurer(15 * buttonScale).lineHeight + 8).rounded(.up))
    }

    private var markBar: CGFloat {
        request.isLargestText ? PuzzleRoom.largeMarkBar
            : max(isTight ? 54 : 58, (measurer(15 * buttonScale).lineHeight + (isTight ? 35 : 40)).rounded(.up))
    }

    /// The section bar's height, the same for every section so the grid
    /// stays where it is, and the size its names are written in.
    private func sectionBar() -> (height: CGFloat, font: CGFloat) {
        let definition = request.definition
        let names = definition.blocks.map(definition.sectionName)
        func lines(_ size: CGFloat, _ width: CGFloat) -> Int {
            names.map { BoardTextFitting.lineCount(of: $0, width: width, text: measurer(size)) }.max() ?? 1
        }
        if request.isLargestText {
            let width = request.size.width - SectionBarMetrics.largeAround
            let size = [24, 22, 20, 17].first { lines($0, width) <= 2 } ?? 17
            return (max(60, CGFloat(lines(size, width)) * measurer(size).lineHeight + 16), size)
        }
        let size = 17 * buttonScale
        let width = request.size.width - SectionBarMetrics.around
        let words = CGFloat(lines(size, width)) * measurer(size).lineHeight + measurer(15 * buttonScale).lineHeight
        return (max(isTight ? 52 : 60, (words + (isTight ? 10 : 14)).rounded(.up)), size)
    }
}

/// The widths in the section bar, for drawing it and for measuring its names.
enum SectionBarMetrics {
    static let margin: CGFloat = 12
    static let arrow: CGFloat = 44
    static let gap: CGFloat = 8
    static let picture: CGFloat = 46
    static let padding: CGFloat = 12
    /// The "Whole Grid" button at the largest text sizes.
    static let largeButton: CGFloat = 138

    /// Everything beside the name: margins, picture and arrows.
    static var around: CGFloat { margin * 2 + (arrow + gap) * 2 + picture + padding * 3 }
    /// The same at the largest text sizes, which have no picture or arrows.
    static var largeAround: CGFloat { gap * 2 + gap + largeButton + padding * 2 }
}
