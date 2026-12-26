// Where everything on the logic grid board goes: the frame of every block,
// square and name, and which square a touch lands on. Pure maths, no views.

import CoreGraphics
import Foundation

/// What each name beside the squares stands for.
enum BoardLabelUnit: Sendable {
    /// One name per row and per column of squares: the items.
    case item
    /// One name per band of blocks: the categories (used by the small overview).
    case category
}

/// One name beside the grid and the space it has.
struct BoardLabel: Equatable, Identifiable, Sendable {
    /// Which name a label shows.
    struct ID: Hashable, Sendable {
        var category: Int
        var item: Int?
    }

    var category: Int
    /// The item within the category, or nil for the category's own name.
    var item: Int?
    var frame: CGRect

    var id: ID { ID(category: category, item: item) }
}

/// One square of the board found from a point.
struct BoardHit: Equatable, Sendable {
    var block: GridBlock
    var rowItem: Int
    var columnItem: Int

    var address: CellAddress { block.address(rowItem: rowItem, columnItem: columnItem) }
}

/// The measured layout of a staircase of blocks (or of one block): square
/// size, the room for names on the left and on top, and the frames that
/// follow from them. The origin is the top-left corner of the whole board.
struct BoardGeometry: Equatable, Sendable {
    /// Categories down the side, top to bottom.
    var rowCategories: [Int]
    /// Categories across the top, left to right.
    var columnCategories: [Int]
    /// The blocks that exist where those rows and columns meet.
    var blocks: [GridBlock]
    var itemCount: Int
    /// The side of one square.
    var cell: CGFloat
    var labelUnit: BoardLabelUnit
    /// How many lines the names beside the squares were given room for.
    var labelLines: Int
    /// Width of the column of names on the left.
    var sideLabelWidth: CGFloat
    /// Height of the row of (rotated) names on top.
    var topLabelHeight: CGFloat
    /// Width of the band of category names left of the item names; 0 when there is none.
    var sideHeaderWidth: CGFloat
    /// Height of the band of category names above the item names; 0 when there is none.
    var topHeaderHeight: CGFloat

    init(definition: GridDefinition, rowCategories: [Int], columnCategories: [Int],
         cell: CGFloat, labelUnit: BoardLabelUnit = .item, labelLines: Int = 1,
         sideLabelWidth: CGFloat, topLabelHeight: CGFloat,
         sideHeaderWidth: CGFloat = 0, topHeaderHeight: CGFloat = 0) {
        self.rowCategories = rowCategories
        self.columnCategories = columnCategories
        self.blocks = rowCategories.flatMap { row in
            columnCategories
                .filter { definition.hasBlock(rowCategory: row, columnCategory: $0) }
                .map { GridBlock(rowCategory: row, columnCategory: $0) }
        }
        self.itemCount = definition.itemCount
        self.cell = cell
        self.labelUnit = labelUnit
        self.labelLines = labelLines
        self.sideLabelWidth = sideLabelWidth
        self.topLabelHeight = topLabelHeight
        self.sideHeaderWidth = sideHeaderWidth
        self.topHeaderHeight = topHeaderHeight
    }

    /// The side of one block of squares.
    var blockSide: CGFloat { cell * CGFloat(itemCount) }

    /// The top-left corner of the first square.
    var gridOrigin: CGPoint {
        CGPoint(x: sideHeaderWidth + sideLabelWidth, y: topHeaderHeight + topLabelHeight)
    }

    /// The size of the whole board, names included.
    var contentSize: CGSize {
        CGSize(width: gridOrigin.x + blockSide * CGFloat(columnCategories.count),
               height: gridOrigin.y + blockSide * CGFloat(rowCategories.count))
    }

    /// True when the whole board fits in a space without scrolling.
    func fits(in available: CGSize) -> Bool {
        contentSize.width <= available.width + 0.5 && contentSize.height <= available.height + 0.5
    }

    /// The frame of a block, or nil when the board has no such block.
    func frame(of block: GridBlock) -> CGRect? {
        guard blocks.contains(block),
              let row = rowCategories.firstIndex(of: block.rowCategory),
              let column = columnCategories.firstIndex(of: block.columnCategory) else { return nil }
        return CGRect(x: gridOrigin.x + blockSide * CGFloat(column),
                      y: gridOrigin.y + blockSide * CGFloat(row),
                      width: blockSide, height: blockSide)
    }

    /// The frame of one square, or nil when the board has no such square.
    func frame(of hit: BoardHit) -> CGRect? {
        guard let block = frame(of: hit.block),
              (0..<itemCount).contains(hit.rowItem), (0..<itemCount).contains(hit.columnItem) else { return nil }
        return CGRect(x: block.minX + cell * CGFloat(hit.columnItem),
                      y: block.minY + cell * CGFloat(hit.rowItem),
                      width: cell, height: cell)
    }

    /// The square under a point, or nil when the point is on a name, in
    /// the empty part of the staircase, or outside the board.
    func hit(at point: CGPoint) -> BoardHit? {
        guard cell > 0, itemCount > 0 else { return nil }
        let x = point.x - gridOrigin.x
        let y = point.y - gridOrigin.y
        guard x >= 0, y >= 0 else { return nil }
        let column = Int(x / blockSide)
        let row = Int(y / blockSide)
        guard rowCategories.indices.contains(row), columnCategories.indices.contains(column) else { return nil }
        let block = GridBlock(rowCategory: rowCategories[row], columnCategory: columnCategories[column])
        guard blocks.contains(block) else { return nil }
        let columnItem = min(itemCount - 1, Int((x - blockSide * CGFloat(column)) / cell))
        let rowItem = min(itemCount - 1, Int((y - blockSide * CGFloat(row)) / cell))
        return BoardHit(block: block, rowItem: rowItem, columnItem: columnItem)
    }

    /// The square of this board that an address names, or nil when the
    /// board does not show that square.
    func hit(for address: CellAddress) -> BoardHit? {
        for block in blocks {
            if block.rowCategory == address.a.category, block.columnCategory == address.b.category {
                return BoardHit(block: block, rowItem: address.a.item, columnItem: address.b.item)
            }
            if block.rowCategory == address.b.category, block.columnCategory == address.a.category {
                return BoardHit(block: block, rowItem: address.b.item, columnItem: address.a.item)
            }
        }
        return nil
    }

    /// The names down the left, top to bottom, each beside its row (or its
    /// band of rows when `labelUnit` is `.category`).
    var sideLabels: [BoardLabel] {
        rowCategories.enumerated().flatMap { index, category -> [BoardLabel] in
            let top = gridOrigin.y + blockSide * CGFloat(index)
            switch labelUnit {
            case .category:
                return [BoardLabel(category: category, item: nil,
                                   frame: CGRect(x: sideHeaderWidth, y: top, width: sideLabelWidth, height: blockSide))]
            case .item:
                return (0..<itemCount).map { item in
                    BoardLabel(category: category, item: item,
                               frame: CGRect(x: sideHeaderWidth, y: top + cell * CGFloat(item),
                                             width: sideLabelWidth, height: cell))
                }
            }
        }
    }

    /// The names across the top, left to right, each above its column (or
    /// its band of columns). The text in them is turned to read upwards.
    var topLabels: [BoardLabel] {
        columnCategories.enumerated().flatMap { index, category -> [BoardLabel] in
            let left = gridOrigin.x + blockSide * CGFloat(index)
            switch labelUnit {
            case .category:
                return [BoardLabel(category: category, item: nil,
                                   frame: CGRect(x: left, y: topHeaderHeight, width: blockSide, height: topLabelHeight))]
            case .item:
                return (0..<itemCount).map { item in
                    BoardLabel(category: category, item: item,
                               frame: CGRect(x: left + cell * CGFloat(item), y: topHeaderHeight,
                                             width: cell, height: topLabelHeight))
                }
            }
        }
    }

    /// The category names in the band at the far left, one per band of rows.
    var sideHeaders: [BoardLabel] {
        guard sideHeaderWidth > 0 else { return [] }
        return rowCategories.enumerated().map { index, category in
            BoardLabel(category: category, item: nil,
                       frame: CGRect(x: 0, y: gridOrigin.y + blockSide * CGFloat(index),
                                     width: sideHeaderWidth, height: blockSide))
        }
    }

    /// The category names in the band at the very top, one per band of columns.
    var topHeaders: [BoardLabel] {
        guard topHeaderHeight > 0 else { return [] }
        return columnCategories.enumerated().map { index, category in
            BoardLabel(category: category, item: nil,
                       frame: CGRect(x: gridOrigin.x + blockSide * CGFloat(index), y: 0,
                                     width: blockSide, height: topHeaderHeight))
        }
    }
}
