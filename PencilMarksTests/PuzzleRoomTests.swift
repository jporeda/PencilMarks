// Tests for how the puzzle screen shares out its room: which form it takes,
// how large the squares are, and that names are never cut short.

import CoreGraphics
import Testing
@testable import PencilMarks

@MainActor
struct PuzzleRoomTests {
    private let phone = CGSize(width: 402, height: 738)

    @Test func onlyTheLargestTextHasTheCard() {
        for (categories, items) in [(4, 5), (6, 8)] {
            let definition = BoardTest.definition(categories: categories, items: items)
            #expect(BoardTest.room(definition, phone).form == .usual)
            #expect(BoardTest.room(definition, phone, scale: 3.27, isLargest: true).form == .card)
        }
    }

    @Test func onlyTheSmallestPuzzleIsPlayedWhole() {
        #expect(BoardTest.room(BoardTest.definition(categories: 3, items: 3), phone).isWholeGrid)
        #expect(!BoardTest.room(BoardTest.definition(categories: 3, items: 4), phone).isWholeGrid)
        #expect(!BoardTest.room(BoardTest.definition(categories: 4, items: 3), phone).isWholeGrid)
    }

    @Test func aWholeGridHasNoSectionBar() {
        let room = BoardTest.room(BoardTest.definition(categories: 3, items: 3), phone)
        #expect(room.sectionBar == 0)
        #expect(room.board.geometry.blocks.count == 3)
        #expect(room.board.geometry.square.width >= 44)
    }

    @Test func theSectionsNameIsWhole() {
        let titles = ["Hobbies", "Birdwatching", "Alexandra Montgomery", "Rooms", "Things", "Bartholomew Winthrop"]
        for size in BoardTest.phones {
            for text in BoardTest.scales where !text.isLargest {
                for (categories, items) in [(3, 4), (4, 5), (6, 8)] {
                    var definition = BoardTest.definition(categories: categories, items: items)
                    for index in 0..<categories { definition.categories[index].name = titles[index] }
                    let room = BoardTest.room(definition, size, scale: text.scale)
                    let comment = "\(categories)x\(items) at \(text.scale) on \(size)"
                    #expect(!room.board.scrollsAcross, "\(comment)")
                    let width = size.width - SectionBarMetrics.around(bar: room.sectionBar)
                    let bold = BoardFonts.measurer(size: room.sectionFont)
                    for name in definition.blocks.map(definition.sectionName) {
                        #expect(BoardTextFitting.words(of: name).allSatisfy { bold.wordWidth($0) <= width }, "\(name): \(comment)")
                        let lines = CGFloat(BoardTextFitting.lineCount(of: name, width: width, text: bold))
                        #expect(lines * bold.lineHeight <= room.sectionBar, "\(name): \(comment)")
                    }
                }
            }
        }
    }

    /// Two rows of buttons, each high enough to tap, and "Everything" whole beside the arrows.
    @Test func theControlsAreLargeEnoughToTapAndRead() {
        for size in BoardTest.phones {
            for text in BoardTest.scales where !text.isLargest {
                let room = BoardTest.room(BoardTest.definition(categories: 6, items: 8), size, scale: text.scale)
                let comment = "\(text.scale) on \(size)"
                #expect((room.controls - ControlPanelMetrics.gap) / 2 >= 44, "\(comment)")
                let around = ControlPanelMetrics.margin * 2 + ControlPanelMetrics.beforePad + ControlPanelMetrics.gap * 2
                let button = (size.width - room.controls - around) / 3 - 6
                let size = 15 * PuzzleRoom.buttonScale(textScale: text.scale)
                let word = BoardFonts.measurer(size: size).wordWidth("Everything")
                // A word too wide for its button shrinks, but stays easy to read.
                #expect(size * min(1, button / word) >= 13, "\(comment)")
            }
        }
    }

    /// Twice the 44 points it needs, wherever the grid and two lines of the clue leave that much.
    @Test func theSectionBarIsDoubledWhereThereIsRoom() {
        let real = CGSize(width: 402, height: 874 - 62 - 54 - 34)
        for size in [real, CGSize(width: 390, height: 709)] {
            #expect(BoardTest.room(BoardTest.definition(categories: 4, items: 5), size).sectionBar == 88)
        }
        let largest = BoardTest.room(BoardTest.weekend, real)
        #expect(largest.sectionBar >= 32 && !largest.board.scrollsDown)
    }

    @Test func twoLinesOfTheClueAndItsButtonsAreWhole() {
        forEveryRoom { size, scale, room, comment in
            guard room.form == .usual else { return }
            let bar = room.isWholeGrid ? 0 : room.sectionBar + PuzzleRoom.gap
            let clue = size.height - bar - room.board.size.height - room.statusRow - room.controls - PuzzleRoom.gap * 3
            let line = BoardFonts.measurer(size: 17 * scale).lineHeight
            #expect(clue >= ClueBoxMetrics.least(line: line) - 0.5, "\(clue): \(comment)")
        }
    }

    /// The section's bar and squares leave the box the height its largest clue needs.
    @Test(arguments: [(3, 4), (4, 4), (4, 5), (4, 6)]) func theLargestClueIsWhole(categories: Int, items: Int) {
        for size in [CGSize(width: 402, height: 724), CGSize(width: 390, height: 709)] {
            let request = PuzzleRoomRequest(definition: BoardTest.definition(categories: categories, items: items), size: size,
                                            hasIcons: true, textScale: 1, isLargestText: false, clue: 195)
            let room = PuzzleRoom.fit(request, measurer: BoardFonts.measurer(size:))
            let bar = room.isWholeGrid ? 0 : room.sectionBar + PuzzleRoom.gap
            let clue = size.height - bar - room.board.size.height - room.statusRow - room.controls - PuzzleRoom.gap * 3
            #expect(clue >= 195 && !room.board.scrollsDown, "\(categories)x\(items) on \(size): \(clue)")
        }
    }

    @Test func squaresStayLargeEnoughToTap() {
        forEveryRoom { _, _, room, comment in
            #expect(room.board.geometry.square.width >= 36, "\(comment)")
            #expect(room.board.geometry.square.height >= 44, "\(comment)")
        }
    }

    @Test func theGridAndWhatIsAroundItFit() {
        forEveryRoom { size, _, room, comment in
            #expect(room.board.size.width <= size.width, "\(comment)")
            let used = room.sectionBar + room.board.size.height + room.controls
                + (room.form == .card ? PuzzleRoom.cardButtons : room.statusRow)
            #expect(used < size.height, "\(comment)")
            #expect(room.board.viewport.height >= room.board.geometry.square.height * 2, "\(comment)")
        }
    }

    @Test func namesOfTwentyLettersAreWholeAtTheSide() {
        forEveryRoom { _, _, room, comment in
            let board = room.board
            let text = BoardFonts.measurer(size: board.fonts.side)
            let icon = board.showsIcons ? BoardLayout.iconSize + BoardLayout.sidePadding.afterIcon : 0
            let before = board.showsIcons ? BoardLayout.sidePadding.before : BoardLayout.slimBefore
            let width = board.sideWidth - before - BoardLayout.sidePadding.after - icon
            for name in BoardTest.longNames.prefix(board.geometry.itemCount) {
                let widest = BoardTextFitting.words(of: name).map(text.wordWidth).max() ?? 0
                #expect(widest <= width, "\(name) has a broken word: \(comment)")
                let lines = CGFloat(BoardTextFitting.lineCount(of: name, width: width, text: text))
                #expect(lines * text.lineHeight <= board.geometry.square.height, "\(name) is too tall: \(comment)")
            }
        }
    }

    @Test func namesOfTwentyLettersAreWholeAcrossTheTop() {
        forEveryRoom { _, _, room, comment in
            let board = room.board
            let text = BoardFonts.measurer(size: board.fonts.head)
            #expect(board.turned.count == board.geometry.columns.count || !room.isWholeGrid, "\(comment)")
            let lines = max(1, Int((board.geometry.square.width - 2) / text.lineHeight))
            for name in BoardTest.longNames.prefix(board.geometry.itemCount) {
                #expect(BoardTextFitting.lineCount(of: name, width: board.headHeight - BoardLayout.turnedPadding, text: text) <= lines,
                        "\(name) doesn't fit turned: \(comment)")
            }
        }
    }

    @Test func everySectionHasTheSameSizesAndItsOwnSquares() {
        let definition = BoardTest.definition(categories: 4, items: 5)
        let first = BoardTest.room(definition, phone).board
        for section in definition.blocks {
            let board = first.showing(section, of: definition)
            #expect(board.geometry.blocks == [section])
            #expect(board.size == first.size)
        }
    }

    /// 402 by 874 less a 62 point status bar, a 54 point title bar and 34 points at the bottom.
    @Test func aPuzzleOfTheLargestSizeIsAllInViewBetweenRealInsets() {
        let size = CGSize(width: 402, height: 874 - 62 - 54 - 34)
        let board = BoardTest.room(BoardTest.weekend, size).board
        #expect(!board.scrollsAcross && !board.scrollsDown, "\(board.size) \(board.viewport)")
        #expect(board.geometry.square == CGSize(width: 38, height: 44))
    }

    @Test func everyColumnIsInViewOnANarrowPhoneAndACutRowLooksCut() {
        let board = BoardTest.room(BoardTest.weekend, CGSize(width: 390, height: 844 - 47 - 54 - 34)).board
        #expect(!board.scrollsAcross)
        #expect(board.geometry.square.width == 36)
        let part = (board.viewport.height / board.geometry.square.height).truncatingRemainder(dividingBy: 1)
        #expect(!board.scrollsDown || (0.29...0.61).contains(part), "\(part)")
    }

    @Test func theLargestPuzzleShowsWholeOnAUsualPhone() {
        let names = ["Ada", "Ben", "Cy", "Birdwatching", "Alexandra Montgomery", "Esme", "Farid", "Gus"]
        let board = BoardTest.room(BoardTest.definition(categories: 6, items: 8, names: names), phone).board
        #expect(!board.scrollsAcross && !board.scrollsDown, "\(board.sideWidth) \(board.size) \(board.viewport)")
    }

    @Test func largeTextIsNeverTradedForAWholeGrid() {
        let definition = BoardTest.definition(categories: 6, items: 8)
        let largest = BoardTest.room(definition, phone, scale: 3.27, isLargest: true).board
        #expect(largest.fonts.side >= 16)
        #expect(largest.scrollsDown)
    }

    @Test func shortNamesAreLevelWithTheirIcons() {
        let board = BoardTest.room(BoardTest.definition(categories: 4, items: 5), phone).board
        #expect(board.turned.isEmpty)
        #expect(board.showsIcons)
        #expect(!board.scrollsAcross && !board.scrollsDown)
        #expect(board.geometry.square.width == 54)
    }

    @Test func aPuzzleWithoutIconsLeavesNoRoomForThem() {
        let definition = BoardTest.definition(categories: 4, items: 5)
        let with = BoardTest.room(definition, phone).board, without = BoardTest.room(definition, phone, hasIcons: false).board
        #expect(!without.showsIcons)
        #expect(without.headHeight < with.headHeight)
    }

    @Test func theColumnStopsGrowingAtItsWidest() {
        let room = BoardTest.room(BoardTest.definition(categories: 6, items: 8), CGSize(width: 1000, height: 900))
        #expect(room.board.size.width <= PuzzleRoom.widest)
    }

    /// Long names in every size of puzzle, on every phone, at every text size.
    private func forEveryRoom(_ check: (CGSize, CGFloat, PuzzleRoom, String) -> Void) {
        for size in BoardTest.phones {
            for text in BoardTest.scales {
                for (categories, items) in [(3, 3), (4, 5), (6, 8)] {
                    let definition = BoardTest.definition(categories: categories, items: items, names: BoardTest.longNames)
                    check(size, text.scale, BoardTest.room(definition, size, scale: text.scale, isLargest: text.isLargest),
                          "\(categories)x\(items) at \(text.scale) on \(size)")
                }
            }
        }
    }
}
