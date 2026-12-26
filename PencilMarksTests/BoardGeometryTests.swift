// Tests for where the board puts its blocks, squares and names, and for
// which square a touch finds.

import CoreGraphics
import Foundation
import Testing
@testable import PencilMarks

/// A grid of `categories` categories with `items` items each.
func boardTestDefinition(categories: Int, items: Int, itemName: String = "Item") -> GridDefinition {
    GridDefinition(categories: (0..<categories).map { category in
        PuzzleCategory(name: "Category \(category)", items: (0..<items).map { "\(itemName) \(category)-\($0)" })
    })
}

struct BoardGeometryTests {
    private func geometry(categories: Int = 4, items: Int = 3, cell: CGFloat = 30) -> BoardGeometry {
        let definition = boardTestDefinition(categories: categories, items: items)
        return BoardGeometry(definition: definition, rowCategories: definition.rowCategories,
                             columnCategories: definition.columnCategories, cell: cell,
                             sideLabelWidth: 80, topLabelHeight: 70, sideHeaderWidth: 20, topHeaderHeight: 24)
    }

    @Test func contentSizeIsNamesPlusSquares() {
        let board = geometry()
        #expect(board.gridOrigin == CGPoint(x: 100, y: 94))
        // 3 column bands and 3 row bands of 3 squares of 30.
        #expect(board.contentSize == CGSize(width: 100 + 270, height: 94 + 270))
    }

    @Test func staircaseLeavesOutTheBlocksBelowTheDiagonal() {
        let board = geometry()
        // Rows are categories 0, 3, 2; columns are 1, 2, 3.
        #expect(board.blocks.count == 6)
        #expect(board.frame(of: GridBlock(rowCategory: 0, columnCategory: 3))
            == CGRect(x: 100 + 180, y: 94, width: 90, height: 90))
        #expect(board.frame(of: GridBlock(rowCategory: 2, columnCategory: 1))
            == CGRect(x: 100, y: 94 + 180, width: 90, height: 90))
        #expect(board.frame(of: GridBlock(rowCategory: 2, columnCategory: 2)) == nil)
        #expect(board.frame(of: GridBlock(rowCategory: 3, columnCategory: 3)) == nil)
    }

    @Test func aPointFindsItsSquare() {
        let board = geometry()
        // Second row band (category 3), second column band (category 2), row 1, column 2.
        let hit = board.hit(at: CGPoint(x: 100 + 90 + 75, y: 94 + 90 + 45))
        #expect(hit == BoardHit(block: GridBlock(rowCategory: 3, columnCategory: 2), rowItem: 1, columnItem: 2))
        #expect(hit?.address == CellAddress(ItemRef(category: 3, item: 1), ItemRef(category: 2, item: 2)))
    }

    @Test func pointsOffTheSquaresFindNothing() {
        let board = geometry()
        #expect(board.hit(at: CGPoint(x: 50, y: 150)) == nil, "on a name at the left")
        #expect(board.hit(at: CGPoint(x: 150, y: 50)) == nil, "on a name at the top")
        #expect(board.hit(at: CGPoint(x: 100 + 200, y: 94 + 200)) == nil, "in the empty part of the staircase")
        #expect(board.hit(at: CGPoint(x: 100 + 271, y: 100)) == nil, "past the right edge")
        #expect(board.hit(at: CGPoint(x: -5, y: -5)) == nil)
    }

    @Test func everySquareIsFoundAtItsOwnCentre() {
        let board = geometry(categories: 6, items: 8)
        var seen = Set<CellAddress>()
        for block in board.blocks {
            for row in 0..<8 {
                for column in 0..<8 {
                    let square = BoardHit(block: block, rowItem: row, columnItem: column)
                    guard let frame = board.frame(of: square) else {
                        Issue.record("no frame for \(square)")
                        continue
                    }
                    #expect(board.hit(at: CGPoint(x: frame.midX, y: frame.midY)) == square)
                    seen.insert(square.address)
                }
            }
        }
        // 15 pairings of 6 categories, 64 squares each, none twice.
        #expect(seen.count == 15 * 64)
    }

    @Test func itemNamesLineUpWithTheirRowsAndColumns() {
        let board = geometry()
        #expect(board.sideLabels.count == 9)
        #expect(board.topLabels.count == 9)
        // The fifth name down is category 3's item 1, beside the fifth row of squares.
        let side = board.sideLabels[4]
        #expect(side.category == 3 && side.item == 1)
        #expect(side.frame == CGRect(x: 20, y: 94 + 120, width: 80, height: 30))
        // The last name across is category 3's item 2, above the last column.
        let top = board.topLabels[8]
        #expect(top.category == 3 && top.item == 2)
        #expect(top.frame == CGRect(x: 100 + 240, y: 24, width: 30, height: 70))
        #expect(board.sideHeaders.map(\.frame.minY) == [94, 184, 274])
        #expect(board.topHeaders.map(\.frame.minX) == [100, 190, 280])
    }

    @Test func overviewNamesEachBandOnce() {
        let definition = boardTestDefinition(categories: 4, items: 5)
        let board = BoardGeometry(definition: definition, rowCategories: definition.rowCategories,
                                  columnCategories: definition.columnCategories, cell: 10,
                                  labelUnit: .category, sideLabelWidth: 60, topLabelHeight: 50)
        #expect(board.sideLabels.map(\.category) == [0, 3, 2])
        #expect(board.sideLabels.allSatisfy { $0.item == nil && $0.frame.height == 50 })
        #expect(board.topLabels.map(\.category) == [1, 2, 3])
        #expect(board.sideHeaders.isEmpty && board.topHeaders.isEmpty)
    }

    @Test func oneBlockBoardHoldsOnlyThatBlock() {
        let definition = boardTestDefinition(categories: 4, items: 4)
        let board = BoardGeometry(definition: definition, rowCategories: [3], columnCategories: [2],
                                  cell: 44, sideLabelWidth: 90, topLabelHeight: 90)
        #expect(board.blocks == [GridBlock(rowCategory: 3, columnCategory: 2)])
        #expect(board.hit(at: CGPoint(x: 90 + 50, y: 90 + 140))?.address
            == CellAddress(ItemRef(category: 3, item: 3), ItemRef(category: 2, item: 1)))
    }
}
