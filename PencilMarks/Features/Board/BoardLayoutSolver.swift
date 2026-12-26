// Chooses the size of the board's squares and the room for its names so
// that every name shows in full and, where it can, the board fits the
// space it is given. Pure maths, no views.

import CoreGraphics
import Foundation

/// What a board has to show and the space it has to show it in.
struct BoardLayoutRequest {
    var definition: GridDefinition
    /// Categories down the side, top to bottom.
    var rowCategories: [Int]
    /// Categories across the top, left to right.
    var columnCategories: [Int]
    /// Whether the names beside the squares are items or whole categories.
    var labelUnit: BoardLabelUnit
    /// Whether category names get their own bands outside the item names.
    var showsCategoryHeaders: Bool
    var available: CGSize
    /// The smallest square allowed. The board scrolls rather than go below it.
    var minCell: CGFloat
    /// The largest square worth drawing.
    var maxCell: CGFloat
    /// The font of the names beside the squares.
    var labelText: BoardTextMeasurer
    /// The font of the category bands.
    var headerText: BoardTextMeasurer
}

/// Solves a `BoardLayoutRequest` into a `BoardGeometry`.
enum BoardLayoutSolver {
    /// Clear space around a name inside its slot, both sides together.
    static let labelPadding: CGFloat = 10
    /// The most lines a name beside the squares may wrap to.
    static let maxLabelLines = 3

    /// The layout with the largest squares that fits the space. When
    /// nothing fits, the layout that overflows least, at the smallest
    /// allowed square, so the board scrolls instead of cutting names off.
    static func solve(_ request: BoardLayoutRequest) -> BoardGeometry {
        let plans = (1...maxLabelLines).map { plan(request, lines: $0) }
        let fitting = plans.filter { $0.fits(in: request.available) }
        // Largest square first (none counts as larger than the largest worth
        // drawing), then the fewest lines.
        func rank(_ plan: BoardGeometry) -> (CGFloat, Int) {
            (min(plan.cell, request.maxCell), -plan.labelLines)
        }
        if let best = fitting.max(by: { rank($0) < rank($1) }) {
            return best
        }
        func overflow(_ plan: BoardGeometry) -> CGFloat {
            max(0, plan.contentSize.width - request.available.width)
                + max(0, plan.contentSize.height - request.available.height)
        }
        return plans.min(by: { (overflow($0), $0.labelLines) < (overflow($1), $1.labelLines) }) ?? plans[0]
    }

    /// The layout when names beside the squares may wrap to `lines` lines.
    private static func plan(_ request: BoardLayoutRequest, lines: Int) -> BoardGeometry {
        let definition = request.definition
        let itemCount = CGFloat(max(1, definition.itemCount))
        // A name's slot is one square thick for items, one whole block for categories.
        let squaresPerLabel: CGFloat = request.labelUnit == .item ? 1 : itemCount
        let thickness = CGFloat(lines) * request.labelText.lineHeight + 1
        let minCell = max(request.minCell, (thickness / squaresPerLabel).rounded(.up))

        let sideWidth = BoardTextFitting.minimalWidth(
            for: names(request.rowCategories, request), lines: lines, text: request.labelText) + labelPadding
        let topHeight = BoardTextFitting.minimalWidth(
            for: names(request.columnCategories, request), lines: lines, text: request.labelText) + labelPadding

        func geometry(cell: CGFloat) -> BoardGeometry {
            let band = cell * itemCount - labelPadding
            let headers = request.showsCategoryHeaders
            return BoardGeometry(
                definition: definition, rowCategories: request.rowCategories,
                columnCategories: request.columnCategories, cell: cell,
                labelUnit: request.labelUnit, labelLines: lines,
                sideLabelWidth: sideWidth, topLabelHeight: topHeight,
                sideHeaderWidth: headers ? headerThickness(request.rowCategories, band: band, request) : 0,
                topHeaderHeight: headers ? headerThickness(request.columnCategories, band: band, request) : 0)
        }

        // Size the category bands for the smallest square (their tallest),
        // see what square the remaining space allows, then size them again.
        let smallest = geometry(cell: minCell)
        let across = CGFloat(max(1, request.columnCategories.count)) * itemCount
        let down = CGFloat(max(1, request.rowCategories.count)) * itemCount
        let fitWidth = (request.available.width - smallest.gridOrigin.x) / across
        let fitHeight = (request.available.height - smallest.gridOrigin.y) / down
        let cell = (min(fitWidth, fitHeight, request.maxCell) * 2).rounded(.down) / 2
        return cell > minCell ? geometry(cell: cell) : smallest
    }

    /// The names that go beside the squares for some categories.
    private static func names(_ categories: [Int], _ request: BoardLayoutRequest) -> [String] {
        let all = request.definition.categories
        let valid = categories.filter { all.indices.contains($0) }
        switch request.labelUnit {
        case .item: return valid.flatMap { all[$0].items }
        case .category: return valid.map { all[$0].name }
        }
    }

    /// How thick a band of category names must be for its tallest name,
    /// when each name wraps within the length of one block.
    private static func headerThickness(_ categories: [Int], band: CGFloat,
                                        _ request: BoardLayoutRequest) -> CGFloat {
        let all = request.definition.categories
        let tallest = categories.filter { all.indices.contains($0) }
            .map { BoardTextFitting.height(of: all[$0].name, width: band, text: request.headerText) }
            .max() ?? request.headerText.lineHeight
        return tallest + 6
    }
}
