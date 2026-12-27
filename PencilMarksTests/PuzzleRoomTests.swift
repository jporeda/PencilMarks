// Tests for how the puzzle screen shares out its room: which form it takes,
// how large the squares are, and that names are never cut short.

import CoreGraphics
import Testing
@testable import PencilMarks

@MainActor
struct PuzzleRoomTests {
    private let phone = CGSize(width: 402, height: 738)

    @Test func theFormFollowsTheRoomNotThePuzzle() {
        let usual = BoardTest.definition(categories: 4, items: 5)
        #expect(BoardTest.room(usual, phone).form == .list)
        #expect(BoardTest.room(BoardTest.definition(categories: 6, items: 8), phone).form == .short)
        #expect(BoardTest.room(BoardTest.definition(categories: 6, items: 8), CGSize(width: 440, height: 1200)).form == .list)
        #expect(BoardTest.room(usual, phone, scale: 3.27, isLargest: true).form == .card)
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

    /// Short names too: they leave the least room beside the squares.
    @Test func theArrowsHaveRoomAndTheSectionsNameIsWhole() {
        let titles = ["Hobbies", "Birdwatching", "Alexandra Montgomery", "Rooms", "Things", "Trains"]
        for size in BoardTest.phones {
            for text in BoardTest.scales where !text.isLargest {
                for (categories, items) in [(3, 4), (4, 3), (4, 5), (6, 8)] {
                    for names in [nil, BoardTest.longNames] {
                        var definition = BoardTest.definition(categories: categories, items: items, names: names)
                        for index in 0..<categories { definition.categories[index].name = titles[index] }
                        let room = BoardTest.room(definition, size, scale: text.scale)
                        let comment = "\(categories)x\(items) at \(text.scale) on \(size), \(names == nil ? "short" : "long")"
                        #expect(room.padSize.width >= SectionPadMetrics.narrowest, "\(comment)")
                        #expect(room.padSize.height >= 80, "\(comment)")
                        #expect(room.corner <= (size.width - room.board.size.width) / 2 + room.board.left, "\(comment)")
                        // Eight long names scroll on a narrow phone, with or without arrows.
                        #expect(names != nil || !room.board.scrollsAcross, "\(comment)")
                        let width = size.width - room.corner - SectionBarMetrics.around
                        let bold = BoardFonts.measurer(size: room.sectionFont)
                        for name in definition.blocks.map(definition.sectionName) {
                            #expect(BoardTextFitting.words(of: name).allSatisfy { bold.wordWidth($0) <= width }, "\(name): \(comment)")
                            let lines = CGFloat(BoardTextFitting.lineCount(of: name, width: width, text: bold))
                            #expect((lines + 0.8) * bold.lineHeight <= room.sectionBar, "\(name): \(comment)")
                        }
                    }
                }
            }
        }
    }

    @Test func onlySectionsOutsideTheLargestTextHaveArrows() {
        #expect(BoardTest.room(BoardTest.definition(categories: 3, items: 3), phone).corner == 0)
        #expect(BoardTest.room(BoardTest.definition(categories: 4, items: 5), phone, scale: 3.27, isLargest: true).corner == 0)
    }

    @Test func squaresStayLargeEnoughToTap() {
        forEveryRoom { _, room, comment in
            #expect(room.board.geometry.square.width >= 36, "\(comment)")
            #expect(room.board.geometry.square.height >= 44, "\(comment)")
        }
    }

    @Test func theGridAndWhatIsUnderItFit() {
        forEveryRoom { size, room, comment in
            #expect(room.board.size.width <= size.width, "\(comment)")
            let used = room.sectionBar + room.board.size.height + room.markBar
                + (room.form == .card ? PuzzleRoom.cardButtons : room.statusRow)
            #expect(used < size.height, "\(comment)")
            #expect(room.board.viewport.height >= room.board.geometry.square.height * 2, "\(comment)")
        }
    }

    @Test func namesOfTwentyLettersAreWholeAtTheSide() {
        forEveryRoom { _, room, comment in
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
        forEveryRoom { _, room, comment in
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
    private func forEveryRoom(_ check: (CGSize, PuzzleRoom, String) -> Void) {
        for size in BoardTest.phones {
            for text in BoardTest.scales {
                for (categories, items) in [(3, 3), (4, 5), (6, 8)] {
                    let definition = BoardTest.definition(categories: categories, items: items, names: BoardTest.longNames)
                    check(size, BoardTest.room(definition, size, scale: text.scale, isLargest: text.isLargest),
                          "\(categories)x\(items) at \(text.scale) on \(size)")
                }
            }
        }
    }
}
