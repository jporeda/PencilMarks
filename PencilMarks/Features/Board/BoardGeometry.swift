// Where the squares of the grid on screen are, and which square a point is
// in. Pure maths. Every point is measured from the top left corner of the
// squares, so the names around them never matter here.

import CoreGraphics
import Foundation

/// One square of one block, by its row and column.
struct BoardHit: Hashable, Sendable {
    var block: GridBlock
    var rowItem: Int
    var columnItem: Int

    var address: CellAddress { block.address(rowItem: rowItem, columnItem: columnItem) }
}

/// The squares on screen: one section, or every section of the smallest puzzles.
struct BoardGeometry: Equatable, Sendable {
    /// The categories down the side, top to bottom.
    let rows: [Int]
    /// The categories across the top, left to right.
    let columns: [Int]
    let itemCount: Int
    let square: CGSize
    /// The blocks that have squares, row by row.
    let blocks: [GridBlock]

    init(definition: GridDefinition, rows: [Int], columns: [Int], square: CGSize) {
        self.rows = rows
        self.columns = columns
        self.square = square
        itemCount = definition.itemCount
        blocks = rows.flatMap { row in
            columns.filter { definition.hasBlock(rowCategory: row, columnCategory: $0) }
                .map { GridBlock(rowCategory: row, columnCategory: $0) }
        }
    }

    /// The size of all the squares together.
    var size: CGSize {
        CGSize(width: square.width * CGFloat(columns.count * itemCount),
               height: square.height * CGFloat(rows.count * itemCount))
    }

    /// Where a block's squares are, or nil when it isn't on screen.
    func frame(of block: GridBlock) -> CGRect? {
        guard blocks.contains(block), let row = rows.firstIndex(of: block.rowCategory),
              let column = columns.firstIndex(of: block.columnCategory) else { return nil }
        let side = CGSize(width: square.width * CGFloat(itemCount), height: square.height * CGFloat(itemCount))
        return CGRect(x: side.width * CGFloat(column), y: side.height * CGFloat(row),
                      width: side.width, height: side.height)
    }

    /// Where a square is, or nil when it isn't on screen.
    func frame(of hit: BoardHit) -> CGRect? {
        guard let block = frame(of: hit.block), (0..<itemCount).contains(hit.rowItem),
              (0..<itemCount).contains(hit.columnItem) else { return nil }
        return CGRect(x: block.minX + square.width * CGFloat(hit.columnItem),
                      y: block.minY + square.height * CGFloat(hit.rowItem),
                      width: square.width, height: square.height)
    }

    /// The square at a point, or nil when the point is on none.
    func hit(at point: CGPoint) -> BoardHit? {
        guard itemCount > 0, point.x >= 0, point.y >= 0, point.x < size.width, point.y < size.height else { return nil }
        let column = Int(point.x / square.width)
        let row = Int(point.y / square.height)
        let block = GridBlock(rowCategory: rows[row / itemCount], columnCategory: columns[column / itemCount])
        guard blocks.contains(block) else { return nil }
        return BoardHit(block: block, rowItem: row % itemCount, columnItem: column % itemCount)
    }

    /// The square of a pairing, or nil when it isn't on screen.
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

    /// How far to scroll so a square is wholly in view, moving no more than needed.
    func offset(revealing hit: BoardHit, in viewport: CGSize, from offset: CGPoint) -> CGPoint {
        guard let frame = frame(of: hit) else { return offset }
        func moved(_ now: CGFloat, _ low: CGFloat, _ high: CGFloat, _ room: CGFloat, _ whole: CGFloat) -> CGFloat {
            let wanted = low < now ? low : (high > now + room ? high - room : now)
            return min(max(0, wanted), max(0, whole - room))
        }
        return CGPoint(x: moved(offset.x, frame.minX, frame.maxX, viewport.width, size.width),
                       y: moved(offset.y, frame.minY, frame.maxY, viewport.height, size.height))
    }
}
