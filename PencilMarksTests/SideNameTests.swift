// Tests for names at the side that take two lines, on the whole grid and in one section.

import CoreGraphics
@testable import PencilMarks
import Testing

@MainActor
struct SideNameTests {
    private static func room(_ one: BoardTest.NameCase) -> PuzzleRoom { PuzzleRoom.fit(one.request, measurer: BoardFonts.measurer(size:)) }

    @Test func namesOfTheWholeGridTakeTwoLinesOnlyWherePlainAndWorthIt() {
        for one in BoardTest.nameCases {
            let grid = BoardTest.whole(one.request, Self.room(one), [.titles, .names]).grid, comment = Comment(rawValue: one.comment)
            let text = BoardFonts.measurer(size: grid.fontSize), room = grid.sideLean?.length ?? grid.band.side - LabeledGridLayout.aroundNames
            let lines = one.names.map { BoardTextFitting.lines(of: $0, width: room, most: grid.sideLines, text: text) }
            for (name, lines) in zip(one.names, lines) {
                #expect(lines.joined(separator: " ") == name && lines.count <= 2, comment)
                #expect(lines.allSatisfy { BoardTextFitting.singleLineWidth(of: $0, text: text) <= room + 0.01 }, "\(name) is cut off, \(comment)")
            }
            // Leaning names have tests of their own.
            guard grid.sideLines > 1, grid.sideLean == nil else { continue }
            #expect(lines.contains { $0.count == 2 }, comment)
            // The same puzzle with every name on one line has narrower squares, or would slide.
            let joined = one.names.map { $0.replacingOccurrences(of: " ", with: ".") }
            var request = one.request
            request.definition = BoardTest.definition(categories: request.definition.categories.count, items: request.definition.itemCount, names: joined)
            let plain = BoardTest.whole(request, Self.room(one), [.titles, .names]).grid
            let slides = plain.left + plain.squares.width > request.size.width
            // Two names are plainly farther apart than the lines of one, unless the squares are much wider for it.
            let isClear = grid.row >= text.lineHeight * 2 + NameLean.between && grid.fontSize >= plain.fontSize
            #expect(slides || grid.square >= plain.square + (isClear ? LabeledGridLayout.leastGain : plain.square * 0.1), comment)
            #expect(grid.row >= text.lineHeight * 2, comment)
        }
    }

    @Test func namesOfASectionAreOnOneLineWhereTheSquaresDontNeedTheRoom() {
        for one in BoardTest.nameCases {
            let board = Self.room(one).board, comment = Comment(rawValue: one.comment)
            let text = BoardFonts.measurer(size: board.fonts.side), padding = BoardLayout.sidePadding
            let around = padding.after + (board.showsIcons ? padding.before + BoardLayout.iconSize + padding.afterIcon : BoardLayout.slimBefore)
            guard board.sideLean == nil else { continue }
            let lines = one.names.map { BoardTextFitting.lines(of: $0, width: board.sideWidth - around, most: .max, text: text).count }
            #expect(board.size.width <= one.request.size.width, comment)
            #expect(lines.allSatisfy { $0 <= 2 }, comment)
            guard lines.contains(2) else { continue }
            #expect(board.geometry.square.height >= text.lineHeight * 2 + NameLean.between, comment)
            let longest = one.names.map { BoardTextFitting.singleLineWidth(of: $0, text: text) }.max() ?? 0
            #expect(longest + around > one.request.size.width / 2 || board.size.width + longest + around - board.sideWidth > one.request.size.width - 8.5,
                    "there is room for one line, \(comment)")
        }
    }

    /// A row that is too low has its names on one line, and so do single words.
    @Test func lowRowsAndSingleWordsStayOnOneLine() {
        func grid(_ names: [String], height: CGFloat) -> LabeledGridLayout {
            LabeledGridLayout(definition: BoardTest.definition(categories: 4, items: 5, names: names), labels: [.titles, .names],
                              page: CGSize(width: 374, height: height), textScale: 1)
        }
        #expect(grid(BoardTest.nameSets[3], height: 720).sideLines == 2)
        #expect(grid(BoardTest.nameSets[3], height: 480).sideLines == 1)
        #expect(grid(BoardTest.nameSets[0].map { $0.replacingOccurrences(of: " ", with: "") }, height: 720).sideLines == 1)
    }
}
