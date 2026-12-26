// Tests that the board's names stay put while its squares scroll, that a
// touch on a held name never marks the square beneath it, that undo and
// redo say which square they changed and how far to scroll to show it,
// and that the board's words and rules are plain to read.

import CoreGraphics
import Foundation
import Testing
import UIKit
@testable import PencilMarks

/// The largest grid (6 categories of 8) with squares of 40: the first
/// square is at (100, 94) and the whole board is 1700 by 1694.
private func largeBoard() -> BoardGeometry {
    let definition = boardTestDefinition(categories: 6, items: 8)
    return BoardGeometry(definition: definition, rowCategories: definition.rowCategories,
                         columnCategories: definition.columnCategories, cell: 40,
                         sideLabelWidth: 80, topLabelHeight: 70, sideHeaderWidth: 20, topHeaderHeight: 24)
}

private func pinning(_ viewport: CGSize, board: BoardGeometry = largeBoard()) -> BoardPinning {
    BoardPinning(geometry: board, viewport: viewport, margin: 8)
}

struct BoardPinningTests {
    @Test func namesStayWhereTheyAreHoweverFarTheSquaresScroll() {
        let held = pinning(CGSize(width: 800, height: 600))
        #expect(held.pinsSideNames && held.pinsTopNames)
        // One margin in, then the names: 8 + 100 across and 8 + 94 down.
        #expect(held.namesEdge(scrolledBy: .zero) == CGPoint(x: 108, y: 102))
        #expect(held.namesEdge(scrolledBy: CGPoint(x: 300, y: 200)) == CGPoint(x: 108, y: 102))
        #expect(held.namesEdge(scrolledBy: held.largestOffset) == CGPoint(x: 108, y: 102))
        // The squares themselves do move.
        #expect(held.viewportPoint(of: CGPoint(x: 500, y: 400), scrolledBy: CGPoint(x: 300, y: 200))
            == CGPoint(x: 208, y: 208))
    }

    @Test func theBoardCanScrollToItsFarCorner() {
        // 1700 + two margins - 800 across; 1694 + two margins - 600 down.
        #expect(pinning(CGSize(width: 800, height: 600)).largestOffset == CGPoint(x: 916, y: 1110))
        // A board smaller than its space does not scroll and sits centred across.
        let small = BoardGeometry(definition: boardTestDefinition(categories: 3, items: 3), rowCategories: [0, 2],
                                  columnCategories: [1, 2], cell: 40, sideLabelWidth: 60, topLabelHeight: 60)
        let centred = pinning(CGSize(width: 800, height: 600), board: small)
        #expect(small.contentSize == CGSize(width: 300, height: 300))
        #expect(centred.largestOffset == .zero)
        #expect(centred.contentOrigin == CGPoint(x: 250, y: 8))
        #expect(centred.namesEdge(scrolledBy: .zero) == CGPoint(x: 310, y: 68))
    }

    @Test func aTouchOnAHeldNameNeverReachesTheSquareBeneathIt() {
        let held = pinning(CGSize(width: 800, height: 600))
        let square = CGPoint(x: 150, y: 300)
        #expect(!held.isUnderNames(square, scrolledBy: .zero))
        // Scrolled 300 sideways, that square is under the names down the left.
        #expect(held.isUnderNames(square, scrolledBy: CGPoint(x: 300, y: 0)))
        // Scrolled 250 down, it is under the names across the top.
        #expect(held.isUnderNames(square, scrolledBy: CGPoint(x: 0, y: 250)))
        // A square further in is still clear.
        #expect(!held.isUnderNames(CGPoint(x: 500, y: 500), scrolledBy: CGPoint(x: 300, y: 250)))
    }

    @Test func namesScrollWithTheSquaresWhenTooFewSquaresWouldShowBesideThem() {
        // 150 wide leaves 42 beside the names: less than two squares of 40.
        let cramped = pinning(CGSize(width: 150, height: 600))
        #expect(!cramped.pinsSideNames)
        #expect(cramped.pinsTopNames)
        #expect(cramped.namesEdge(scrolledBy: CGPoint(x: 50, y: 200)) == CGPoint(x: 58, y: 102))
        // Once the names have scrolled away, the squares where they were can be touched.
        #expect(!cramped.isUnderNames(CGPoint(x: 150, y: 300), scrolledBy: CGPoint(x: 140, y: 0)))
        // Exactly two squares of room is enough to hold the names.
        #expect(pinning(CGSize(width: 188, height: 600)).pinsSideNames)
        #expect(!pinning(CGSize(width: 187, height: 600)).pinsSideNames)
        #expect(!pinning(CGSize(width: 800, height: 181)).pinsTopNames)
    }

    @Test func aCategoryNameFollowsThePartOfItsBandThatIsInView() {
        // A band from 0 to 240 whose name needs 140.
        let band: ClosedRange<CGFloat> = 0...240
        // All in view: the name has the whole band.
        #expect(BoardPinning.heldSpan(of: band, visible: -50...500, need: 140) == 0...240)
        // The first 60 scrolled away: the name moves into the 180 still in view.
        #expect(BoardPinning.heldSpan(of: band, visible: 60...500, need: 140) == 60...240)
        // Only 90 left in view: the name keeps its 140 and is pushed out with the band's end.
        #expect(BoardPinning.heldSpan(of: band, visible: 150...500, need: 140) == 100...240)
        // The band coming in from the far side, 120 of it in view: the name starts at the band's start.
        #expect(BoardPinning.heldSpan(of: band, visible: -300...120, need: 140) == 0...140)
        // A name that needs more than its band (it wraps) always has the whole band.
        #expect(BoardPinning.heldSpan(of: band, visible: 60...500, need: 400) == 0...240)
    }

    @Test func categoryNamesAcrossTheTopAndDownTheSideFollowTheScrolling() {
        let board = largeBoard()
        let held = pinning(CGSize(width: 800, height: 600))
        // Scrolled 100 across and 500 down. Across, the squares in view run from board
        // x 200 to 892; the first band (100 to 420) keeps 200 to 420. Down, they run
        // from board y 594 to 1092: the second band of rows (414 to 734) keeps 594 to 734.
        let offset = CGPoint(x: 100, y: 500)
        let top = held.heldHeaders(board.topHeaders, acrossTop: true, scrolledBy: offset) { _ in 120 }
        #expect(top[0].frame == CGRect(x: 200, y: 0, width: 220, height: 24))
        #expect(top[1].frame == board.topHeaders[1].frame)
        let side = held.heldHeaders(board.sideHeaders, acrossTop: false, scrolledBy: offset) { _ in 120 }
        #expect(side[1].frame == CGRect(x: 0, y: 594, width: 20, height: 140))
        // Unscrolled, the bands wholly in view keep their frames; the third (740 to 1060),
        // cut off by the viewport's edge at board x 792, keeps its name at its near end.
        let still = held.heldHeaders(board.topHeaders, acrossTop: true, scrolledBy: .zero) { _ in 120 }
        #expect(Array(still[0...1]) == Array(board.topHeaders[0...1]))
        #expect(still[2].frame == CGRect(x: 740, y: 0, width: 120, height: 24))
    }

    @Test func revealingASquareScrollsOnlyAsFarAsNeeded() {
        let held = pinning(CGSize(width: 800, height: 600))
        // A square 25 columns along in the second row.
        let far = CGRect(x: 1100, y: 134, width: 40, height: 40)
        // From the start: far enough that its right edge (8 + 1140) is at 800.
        #expect(held.offset(revealing: far, from: .zero) == CGPoint(x: 348, y: 0))
        // Already in view sideways, but under the top names: scroll up until
        // its top edge is just below them, and leave the sideways scroll alone.
        #expect(held.offset(revealing: far, from: CGPoint(x: 900, y: 300)) == CGPoint(x: 900, y: 40))
        // Fully in view: nothing moves.
        #expect(held.offset(revealing: far, from: CGPoint(x: 400, y: 20)) == CGPoint(x: 400, y: 20))
        // The first square, hidden under the names from the far corner: back to the start.
        let first = CGRect(x: 100, y: 94, width: 40, height: 40)
        #expect(held.offset(revealing: first, from: CGPoint(x: 916, y: 1110)) == .zero)
        // The last square of the first row never asks for more than the board can scroll.
        let last = CGRect(x: 1660, y: 94, width: 40, height: 40)
        #expect(held.offset(revealing: last, from: .zero) == CGPoint(x: 908, y: 0))
    }

    @Test func revealingASquareWorksWhenTheNamesAreNotHeld() {
        let cramped = pinning(CGSize(width: 150, height: 600))
        // The first column, from far to the right: its left edge (8 + 100) comes to the viewport's edge.
        #expect(cramped.offset(revealing: CGRect(x: 100, y: 94, width: 40, height: 40),
                               from: CGPoint(x: 500, y: 0)) == CGPoint(x: 108, y: 0))
    }

    @Test func aBoardFindsTheSquareAnAddressNames() {
        let board = largeBoard()
        // Category 3 item 5 with category 2 item 1: the block with 3 down the side and 2 across.
        let address = CellAddress(ItemRef(category: 2, item: 1), ItemRef(category: 3, item: 5))
        #expect(board.hit(for: address) == BoardHit(block: GridBlock(rowCategory: 3, columnCategory: 2),
                                                    rowItem: 5, columnItem: 1))
        #expect(board.hit(for: address)?.address == address)
        // A board of one block has only that block's squares.
        let definition = boardTestDefinition(categories: 4, items: 4)
        let one = BoardGeometry(definition: definition, rowCategories: [0], columnCategories: [1],
                                cell: 44, sideLabelWidth: 90, topLabelHeight: 90)
        #expect(one.hit(for: CellAddress(ItemRef(category: 0, item: 2), ItemRef(category: 1, item: 3)))
            == BoardHit(block: GridBlock(rowCategory: 0, columnCategory: 1), rowItem: 2, columnItem: 3))
        #expect(one.hit(for: CellAddress(ItemRef(category: 2, item: 1), ItemRef(category: 3, item: 1))) == nil)
    }
}

struct BoardRevealTests {
    private let first = CellAddress(ItemRef(category: 0, item: 0), ItemRef(category: 1, item: 0))
    private let second = CellAddress(ItemRef(category: 2, item: 3), ItemRef(category: 3, item: 1))

    @Test func undoAndRedoNameTheSquareTheyChanged() {
        var work = GridWork()
        work.cycleMark(at: first)
        work.cycleMark(at: second)
        let marked = work
        work.undo()
        let undone = work
        #expect(BoardReveal.squareChangedByUndoOrRedo(from: marked, to: undone) == second)
        work.undo()
        #expect(BoardReveal.squareChangedByUndoOrRedo(from: undone, to: work) == first)
        let before = work
        work.redo()
        #expect(BoardReveal.squareChangedByUndoOrRedo(from: before, to: work) == first)
    }

    @Test func otherChangesNameNoSquare() {
        var work = GridWork()
        let empty = work
        work.cycleMark(at: first)
        #expect(BoardReveal.squareChangedByUndoOrRedo(from: empty, to: work) == nil, "a tap")
        #expect(BoardReveal.squareChangedByUndoOrRedo(from: work, to: work) == nil, "no change")
        let marked = work
        work.undo()
        let undone = work
        work.cycleMark(at: second)
        #expect(BoardReveal.squareChangedByUndoOrRedo(from: undone, to: work) == nil, "a tap that clears redo")
        work.reset()
        #expect(BoardReveal.squareChangedByUndoOrRedo(from: marked, to: work) == nil, "a restart")
    }
}

struct BoardWordingTests {
    @Test func aBlockIsCalledASectionAndCountedFromOne() {
        #expect(BoardDescriptions.sectionPosition(index: 1, count: 6) == "Section 2 of 6")
        #expect(BoardDescriptions.sectionPosition(index: 0, count: 1) == "Section 1 of 1")
    }

    /// The thin rules stand out from the paper by at least 3 to 1 (the
    /// usual floor for lines that carry meaning) in light and dark mode,
    /// and the thick rules by more.
    @Test(arguments: [UIUserInterfaceStyle.light, .dark])
    func rulesStandOutFromThePaper(style: UIUserInterfaceStyle) {
        let traits = UITraitCollection(userInterfaceStyle: style)
        let paper = luminance(of: BoardPainter.paperColor, over: nil, traits: traits)
        let thin = luminance(of: BoardPainter.thinRuleColor, over: BoardPainter.paperColor, traits: traits)
        let thick = luminance(of: BoardPainter.thickRuleColor, over: BoardPainter.paperColor, traits: traits)
        #expect(contrast(thin, paper) >= 3)
        #expect(contrast(thick, paper) > contrast(thin, paper) * 1.5)
    }

    private func contrast(_ first: CGFloat, _ second: CGFloat) -> CGFloat {
        (max(first, second) + 0.05) / (min(first, second) + 0.05)
    }

    /// The relative luminance of a colour drawn over a backing colour.
    private func luminance(of color: UIColor, over backing: UIColor?, traits: UITraitCollection) -> CGFloat {
        func parts(_ color: UIColor) -> (rgb: [CGFloat], alpha: CGFloat) {
            var red: CGFloat = 0, green: CGFloat = 0, blue: CGFloat = 0, alpha: CGFloat = 0
            color.resolvedColor(with: traits).getRed(&red, green: &green, blue: &blue, alpha: &alpha)
            return ([red, green, blue], alpha)
        }
        let top = parts(color)
        let under = backing.map { parts($0).rgb } ?? [0, 0, 0]
        let mixed = zip(top.rgb, under).map { $0 * top.alpha + $1 * (1 - top.alpha) }
        let linear = mixed.map { $0 <= 0.03928 ? $0 / 12.92 : pow(($0 + 0.055) / 1.055, 2.4) }
        return 0.2126 * linear[0] + 0.7152 * linear[1] + 0.0722 * linear[2]
    }
}
