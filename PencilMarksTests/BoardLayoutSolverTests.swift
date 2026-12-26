// Tests that the board's layout gives every name the room it needs and
// keeps squares a tappable size, on phone and tablet sized spaces.

import CoreGraphics
import Foundation
import SwiftUI
import Testing
import UIKit
@testable import PencilMarks

/// A made-up font for tests: every character is 6 wide, lines are 16 high.
private var fakeText: BoardTextMeasurer {
    BoardTextMeasurer(lineHeight: 16, spaceWidth: 6, wordWidth: { CGFloat($0.count) * 6 })
}

private let longName = "Professor Plumington"

/// A grid whose every name is 20 characters long.
private func longNamedDefinition(categories: Int, items: Int) -> GridDefinition {
    GridDefinition(categories: (0..<categories).map { category in
        PuzzleCategory(name: "Category Number \(category)ab",
                       items: (0..<items).map { "Professor Plumingto\($0)" })
    })
}

private func request(_ definition: GridDefinition, space: CGSize, minCell: CGFloat,
                     text: BoardTextMeasurer = fakeText, headerText: BoardTextMeasurer = fakeText) -> BoardLayoutRequest {
    BoardLayoutRequest(definition: definition, rowCategories: definition.rowCategories,
                       columnCategories: definition.columnCategories, labelUnit: .item,
                       showsCategoryHeaders: true, available: space, minCell: minCell, maxCell: 44,
                       labelText: text, headerText: headerText)
}

private func oneBlockRequest(_ definition: GridDefinition, space: CGSize,
                             text: BoardTextMeasurer = fakeText) -> BoardLayoutRequest {
    BoardLayoutRequest(definition: definition, rowCategories: [0], columnCategories: [1], labelUnit: .item,
                       showsCategoryHeaders: false, available: space, minCell: 36, maxCell: 44,
                       labelText: text, headerText: text)
}

struct BoardTextFittingTests {
    @Test func countsLinesByWholeWords() {
        // "Professor" is 54 wide, "Plumington" 60, together with a space 120.
        #expect(BoardTextFitting.lineCount(of: longName, width: 120, text: fakeText) == 1)
        #expect(BoardTextFitting.lineCount(of: longName, width: 119, text: fakeText) == 2)
        #expect(BoardTextFitting.lineCount(of: longName, width: 60, text: fakeText) == 2)
        // Narrower than a word: the word has to break.
        #expect(BoardTextFitting.lineCount(of: longName, width: 40, text: fakeText) == 4)
        #expect(BoardTextFitting.lineCount(of: "", width: 40, text: fakeText) == 1)
    }

    @Test func narrowestWidthNeverBreaksAWord() {
        #expect(BoardTextFitting.minimalWidth(for: [longName], lines: 1, text: fakeText) == 120)
        #expect(BoardTextFitting.minimalWidth(for: [longName], lines: 2, text: fakeText) == 60)
        // A third line can't help: the widest word still sets the width.
        #expect(BoardTextFitting.minimalWidth(for: [longName], lines: 3, text: fakeText) == 60)
        // "a bb ccc dddd" on two lines: "a bb ccc" (48) then "dddd".
        #expect(BoardTextFitting.minimalWidth(for: ["a bb ccc dddd"], lines: 2, text: fakeText) == 48)
        #expect(BoardTextFitting.minimalWidth(for: [], lines: 2, text: fakeText) == 0)
    }
}

struct BoardLayoutSolverTests {
    /// Every name beside the squares has a slot long enough for its
    /// widest line and thick enough for its lines.
    private func expectNamesFit(_ board: BoardGeometry, _ definition: GridDefinition,
                                text: BoardTextMeasurer, sourceLocation: SourceLocation = #_sourceLocation) {
        for (labels, isTurned) in [(board.sideLabels, false), (board.topLabels, true)] {
            for label in labels {
                let name = label.item.map { definition.name(of: ItemRef(category: label.category, item: $0)) }
                    ?? definition.categories[label.category].name
                let length = (isTurned ? label.frame.height : label.frame.width) - 6
                let thickness = isTurned ? label.frame.width : label.frame.height
                let widestWord = BoardTextFitting.words(of: name).map(text.wordWidth).max() ?? 0
                #expect(widestWord <= length, "\(name) would break a word", sourceLocation: sourceLocation)
                #expect(BoardTextFitting.height(of: name, width: length, text: text) <= thickness,
                        "\(name) needs more lines than it has", sourceLocation: sourceLocation)
            }
        }
        for (labels, isTurned) in [(board.topHeaders, false), (board.sideHeaders, true)] {
            for label in labels {
                let name = definition.categories[label.category].name
                let length = (isTurned ? label.frame.height : label.frame.width) - 6
                let thickness = isTurned ? label.frame.width : label.frame.height
                #expect(BoardTextFitting.height(of: name, width: length, text: text) <= thickness,
                        "\(name) needs more lines than its band has", sourceLocation: sourceLocation)
            }
        }
    }

    @Test func tabletShowsAWholeMidSizedGridWithoutScrolling() {
        // iPad landscape beside the 360 panel.
        let definition = longNamedDefinition(categories: 4, items: 5)
        let space = CGSize(width: 800, height: 700)
        let board = BoardLayoutSolver.solve(request(definition, space: space, minCell: 30))
        #expect(board.fits(in: space))
        #expect(board.cell >= 30 && board.cell <= 44)
        expectNamesFit(board, definition, text: fakeText)
    }

    @Test func squaresGrowToFillSpareRoomButStopAt44() {
        let definition = boardTestDefinition(categories: 3, items: 3)
        let board = BoardLayoutSolver.solve(request(definition, space: CGSize(width: 1000, height: 900), minCell: 30))
        #expect(board.cell == 44)
        #expect(board.labelLines == 1)
    }

    @Test func theLargestGridScrollsRatherThanShrinkItsSquares() {
        let definition = longNamedDefinition(categories: 6, items: 8)
        let space = CGSize(width: 800, height: 700)
        let board = BoardLayoutSolver.solve(request(definition, space: space, minCell: 30))
        #expect(!board.fits(in: space))
        #expect(board.cell >= 30)
        expectNamesFit(board, definition, text: fakeText)
    }

    @Test func everySizeOfGridKeepsNamesWholeAndSquaresTappable() {
        let spaces = [CGSize(width: 358, height: 560), CGSize(width: 760, height: 230),
                      CGSize(width: 458, height: 900), CGSize(width: 990, height: 700)]
        for categories in GridDefinition.categoryCountRange {
            for items in GridDefinition.itemCountRange {
                let definition = longNamedDefinition(categories: categories, items: items)
                for space in spaces {
                    let whole = BoardLayoutSolver.solve(request(definition, space: space, minCell: 30))
                    #expect(whole.cell >= 30)
                    expectNamesFit(whole, definition, text: fakeText)
                    let block = BoardLayoutSolver.solve(oneBlockRequest(definition, space: space))
                    #expect(block.cell >= 36)
                    expectNamesFit(block, definition, text: fakeText)
                }
            }
        }
    }

    @Test func phoneFitsABlockOfEightWithLongNamesAcrossItsWidth() {
        // iPhone portrait: 8 squares of at least 36 and 20-character names, no sideways scrolling.
        let definition = longNamedDefinition(categories: 4, items: 8)
        let space = CGSize(width: 374, height: 560)
        let board = BoardLayoutSolver.solve(oneBlockRequest(definition, space: space))
        #expect(board.fits(in: space))
        #expect(board.cell >= 36)
        #expect(board.labelLines == 2)
        expectNamesFit(board, definition, text: fakeText)
    }

    @Test func phoneGivesASmallBlockFullSizeSquares() {
        let definition = longNamedDefinition(categories: 3, items: 4)
        let board = BoardLayoutSolver.solve(oneBlockRequest(definition, space: CGSize(width: 374, height: 560)))
        #expect(board.cell == 44)
    }

    @Test func overviewFitsThePhoneAndNamesEveryCategoryInFull() {
        let definition = longNamedDefinition(categories: 5, items: 6)
        let space = CGSize(width: 374, height: 520)
        let board = BoardLayoutSolver.solve(BoardLayoutRequest(
            definition: definition, rowCategories: definition.rowCategories,
            columnCategories: definition.columnCategories, labelUnit: .category,
            showsCategoryHeaders: false, available: space, minCell: 6, maxCell: 22,
            labelText: fakeText, headerText: fakeText))
        #expect(board.fits(in: space))
        #expect(board.sideLabels.count == 4 && board.topLabels.count == 4)
        expectNamesFit(board, definition, text: fakeText)
    }

    @Test func veryLargeTextGrowsTheSquaresInsteadOfCuttingNames() {
        // Lines 40 high and characters 18 wide: far too big for a 36 square.
        let huge = BoardTextMeasurer(lineHeight: 40, spaceWidth: 18, wordWidth: { CGFloat($0.count) * 18 })
        let definition = longNamedDefinition(categories: 4, items: 8)
        let board = BoardLayoutSolver.solve(oneBlockRequest(definition, space: CGSize(width: 374, height: 560), text: huge))
        #expect(board.cell >= 40)
        expectNamesFit(board, definition, text: huge)
    }

    @Test func aBoardThatMustScrollWrapsNamesToKeepTheMostSquaresInView() {
        // Lines 25 high, characters 12 wide: a name is 240 on one line and
        // 120 on two, and two lines need squares of 51 instead of 36.
        let large = BoardTextMeasurer(lineHeight: 25, spaceWidth: 12, wordWidth: { CGFloat($0.count) * 12 })
        let definition = longNamedDefinition(categories: 4, items: 8)
        let space = CGSize(width: 394, height: 320)
        let board = BoardLayoutSolver.solve(oneBlockRequest(definition, space: space, text: large))
        #expect(!board.fits(in: space))
        // One line leaves (394 - 250) / 36 = 4 columns by under 2 rows in view;
        // two lines leave (394 - 130) / 51 = 5.2 columns by 3.7 rows.
        #expect(board.labelLines == 2)
        #expect(board.cell == 51)
        #expect(board.sideLabelWidth == 130)
        #expect(BoardLayoutSolver.squaresInView(board, in: space) > 19)
        expectNamesFit(board, definition, text: large)
    }

    @Test func squaresInViewCountsWhatShowsBesideTheNames() {
        let definition = boardTestDefinition(categories: 4, items: 8)
        let board = BoardGeometry(definition: definition, rowCategories: [0], columnCategories: [1],
                                  cell: 40, sideLabelWidth: 100, topLabelHeight: 80)
        // 300 beside the names is 7.5 columns; 160 below them is 4 rows.
        #expect(BoardLayoutSolver.squaresInView(board, in: CGSize(width: 400, height: 240)) == 30)
        // Never more than the board has, never less than none.
        #expect(BoardLayoutSolver.squaresInView(board, in: CGSize(width: 4000, height: 4000)) == 64)
        #expect(BoardLayoutSolver.squaresInView(board, in: CGSize(width: 90, height: 240)) == 0)
    }

    /// The real fonts, at the default and the largest text size: the room
    /// the solver gives each name is enough for UIKit to lay the name out
    /// in the font the labels are drawn with.
    @MainActor
    @Test(arguments: [DynamicTypeSize.large, .xxxLarge, .accessibility5])
    func realFontsFitTheRoomTheyAreGiven(size: DynamicTypeSize) {
        let fonts = BoardFonts(dynamicTypeSize: size, isCompact: true)
        let definition = longNamedDefinition(categories: 4, items: 8)
        let board = BoardLayoutSolver.solve(
            oneBlockRequest(definition, space: CGSize(width: 374, height: 560), text: fonts.labelMeasurer))
        #expect(board.cell >= 36)
        for (labels, isTurned) in [(board.sideLabels, false), (board.topLabels, true)] {
            for label in labels {
                let name = definition.name(of: ItemRef(category: label.category, item: label.item ?? 0))
                let length = (isTurned ? label.frame.height : label.frame.width) - 6
                let thickness = isTurned ? label.frame.width : label.frame.height
                let laidOut = (name as NSString).boundingRect(
                    with: CGSize(width: length, height: .greatestFiniteMagnitude),
                    options: [.usesLineFragmentOrigin, .usesFontLeading],
                    attributes: [.font: fonts.label], context: nil)
                #expect(laidOut.height <= thickness + 0.5, "\(name) at \(size)")
                #expect(laidOut.width <= length + 0.5, "\(name) at \(size)")
            }
        }
    }
}

struct BoardDescriptionsTests {
    @Test func squaresSayTheirMarkAndWhoMadeIt() {
        #expect(BoardDescriptions.cellLabel(rowItem: "Ada", columnItem: "Library") == "Ada, Library")
        #expect(BoardDescriptions.cellValue(mark: .blank, isConflict: false) == "blank")
        #expect(BoardDescriptions.cellValue(mark: EffectiveMark(mark: .no, isFromHelp: false), isConflict: false) == "cross")
        #expect(BoardDescriptions.cellValue(mark: EffectiveMark(mark: .no, isFromHelp: true), isConflict: false)
            == "cross, added by help")
        #expect(BoardDescriptions.cellValue(mark: EffectiveMark(mark: .yes, isFromHelp: true), isConflict: true)
            == "dot, added by help, mistake")
        #expect(BoardDescriptions.cellValue(mark: .blank, isConflict: true) == "blank, mistake")
    }

    @Test func helpMarksAreDrawnLighterInShapeNotOnlyColour() {
        let own = BoardMarkStyle(isFromHelp: false, cell: 40)
        let help = BoardMarkStyle(isFromHelp: true, cell: 40)
        #expect(help.lineWidth < own.lineWidth)
        #expect(help.extent < own.extent)
        #expect(own.isFilled && !help.isFilled)
    }
}
