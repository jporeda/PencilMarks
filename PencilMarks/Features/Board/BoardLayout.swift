// How the grid and the names around it fit the room they have: how large
// the squares are, whether the names across the top are level or turned,
// and what scrolls when it can't all show. Pure maths on measured words.

import SwiftUI

/// What a grid has to fit into, and how large its names would like to be.
struct BoardRequest {
    var definition: GridDefinition
    /// The categories down the side and across the top of the part on screen.
    var rows: [Int]
    var columns: [Int]
    var width: CGFloat
    /// The most height the names and squares may take together.
    var height: CGFloat
    /// Whether the names have icons that could be shown.
    var hasIcons: Bool
    /// One section shows its two categories' names at its edges, where that leaves its squares in view.
    var showsTitles = false
    /// How much larger than usual the person's text is; 1 is usual.
    var textScale: CGFloat
    /// Measures words in the names' font at a size.
    var measurer: (CGFloat) -> BoardTextMeasurer
}

/// The sizes of the grid on screen. The same for every section of a
/// puzzle, so moving between sections never moves the squares.
struct BoardLayout: Equatable {
    var geometry: BoardGeometry
    var fonts: BoardFonts
    var showsIcons: Bool
    /// Larger icons stand in for the names.
    var showsOnlyIcons = false
    /// The width of the names down the side, and of the turned category names before them.
    var sideWidth: CGFloat
    var sideTitleWidth: CGFloat
    /// The height of the names across the top, and of the category names above them.
    var headHeight: CGFloat
    var headTitleHeight: CGFloat
    /// The categories whose names across the top are turned, as one is too long to be level.
    var turned: Set<Int>
    /// How the turned names lean.
    var lean: NameLean?
    /// How the names at the side lean. Nil when they are level.
    var sideLean: NameLean?
    /// The part of the side names' room at the squares that their icons stand in, when they lean.
    var sideStraight: CGFloat = 0
    /// The room the squares show in. Smaller than the squares when they scroll.
    var viewport: CGSize

    var scrollsAcross: Bool { viewport.width < geometry.size.width }
    var scrollsDown: Bool { viewport.height < geometry.size.height }
    /// The ways the squares scroll.
    var scrolling: Axis.Set {
        var axes: Axis.Set = []
        if scrollsAcross { axes.insert(.horizontal) }
        if scrollsDown { axes.insert(.vertical) }
        return axes
    }
    var left: CGFloat { sideTitleWidth + sideWidth }
    var top: CGFloat { headTitleHeight + headHeight }
    /// The size of the names and the squares in view.
    var size: CGSize { CGSize(width: left + viewport.width, height: top + viewport.height) }
}

extension BoardLayout {
    /// The same sizes with another section's squares and names.
    func showing(_ section: GridBlock, of definition: GridDefinition) -> BoardLayout {
        var layout = self
        layout.geometry = BoardGeometry(definition: definition, rows: [section.rowCategory],
                                        columns: [section.columnCategory], square: geometry.square)
        return layout
    }
}

extension BoardLayout {
    /// The room around an icon that stands in for its name.
    private static let aroundIcon: CGFloat = 8
    private static let iconBands: ClosedRange<CGFloat> = 26...38
    /// The size of such an icon.
    var largeIcon: CGFloat { min(sideWidth, headHeight) - Self.aroundIcon }

    /// The same place with icons for the names: what the names took goes to the
    /// squares, and nothing around the grid moves.
    func withOnlyIcons(definition: GridDefinition, width: CGFloat) -> BoardLayout {
        var layout = self
        layout.showsIcons = true
        layout.showsOnlyIcons = true
        layout.turned = []
        layout.lean = nil
        let columns = CGFloat(geometry.itemCount * geometry.columns.count), rows = CGFloat(geometry.itemCount * geometry.rows.count)
        // Low names leave less for the icons than their usual size, rather than cutting off a row.
        let lowest = Self.smallestSquare.height
        let band = min(Self.iconBands.upperBound, max(Self.iconBands.lowerBound, (size.height - headTitleHeight - lowest * rows).rounded(.down)))
        layout.headHeight = band
        layout.sideWidth = Self.iconBands.upperBound
        let room = CGSize(width: max(0, width - layout.left - Self.rightMargin), height: max(0, size.height - layout.top))
        let square = CGSize(width: max(Self.narrowSquare, (room.width / columns).rounded(.down)), height: max(lowest, (room.height / rows).rounded(.down)))
        layout.geometry = BoardGeometry(definition: definition, rows: geometry.rows, columns: geometry.columns, square: square)
        layout.viewport = CGSize(width: min(layout.geometry.size.width, room.width), height: min(layout.geometry.size.height, room.height))
        return layout
    }

    /// The same with higher rows, which share the height nothing else needs.
    func taller(by spare: CGFloat, definition: GridDefinition) -> BoardLayout {
        let more = (spare / CGFloat(geometry.itemCount * max(1, geometry.rows.count))).rounded(.down)
        guard more >= 1, !scrollsDown else { return self }
        var layout = self
        layout.geometry = BoardGeometry(definition: definition, rows: geometry.rows, columns: geometry.columns,
                                        square: CGSize(width: geometry.square.width, height: geometry.square.height + more))
        layout.viewport.height = layout.geometry.size.height
        return layout
    }
}

extension BoardLayout {
    /// The narrowest square, and the lowest.
    static let smallestSquare = CGSize(width: 38, height: 44)
    /// Squares may be this narrow when that brings every column into view.
    static let narrowSquare: CGFloat = 36
    /// The widest square, and the widest with fewer than five items.
    static let widestSquare: CGFloat = 54
    static let widestSquareOfFew: CGFloat = 78
    /// The height of a row with fewer than five items, and with large text.
    private static let roomyRow: CGFloat = 52
    /// Clear space at the right of the squares, so the last column isn't at the screen's edge.
    static let rightMargin: CGFloat = 8
    /// The same without icons, where every point goes to the names and squares.
    static let slimMargin: CGFloat = 2
    static let slimBefore: CGFloat = 4
    static let iconSize: CGFloat = 20
    /// Space before a name at the side, between its icon and its words, and after it.
    static let sidePadding: (before: CGFloat, afterIcon: CGFloat, after: CGFloat) = (8, 6, 4)
    /// The most of the width the names at the side may take.
    static let largestSideShare: CGFloat = 0.5
    /// The smallest names for someone who asked for larger text.
    private static let smallestLargeName: CGFloat = 16
    /// Clear space at the two ends of a turned name.
    static let turnedPadding: CGFloat = 5
    /// The longest a turned name may be before it has to shrink.
    static let longestTurnedName: CGFloat = 250

    /// The best fit for one section, or the first that keeps enough squares
    /// in view when it can't all show. Icons go first, then the larger
    /// names at the side; names shrink further only if too few squares
    /// would be left.
    static func section(_ request: BoardRequest) -> BoardLayout {
        if request.showsTitles {
            var plain = request
            plain.showsTitles = false
            let titled = bestSection(request)
            // The squares come first: no titles where they would make the grid slide.
            if !titled.scrolling.isEmpty { return bestSection(plain) }
            return titled
        }
        return bestSection(request)
    }

    private static func bestSection(_ request: BoardRequest) -> BoardLayout {
        let tries = attempts(for: request)
        let layouts = tries.map { layout(request, fonts: $0.fonts, icons: $0.icons, showsTitles: request.showsTitles) }
        // Someone who asked for larger text gets scrolling before small names.
        let least = request.textScale > 1.2 ? smallestLargeName : 0
        let readable = layouts.filter { $0.fonts.side >= least }
        // Squares that scroll need all the room there is.
        let plain = readable.filter { !$0.showsIcons }
        let count = CGFloat(request.definition.itemCount)
        let whole = readable.filter { !$0.scrollsAcross && !$0.scrollsDown }
        // Smaller names come before squares under the usual width.
        return whole.first { $0.geometry.square.width >= smallestSquare.width }
            ?? whole.first
            ?? plain.first { !$0.scrollsAcross && $0.squaresInView.rows >= min(4, count) }
            ?? plain.first { $0.squaresInView.columns >= 3 && $0.squaresInView.rows >= min(3, count) }
            ?? layouts[layouts.count - 1]
    }

    /// The whole grid at once, or nil when its squares would be under
    /// 44 by 44 or would scroll. Only 3 categories of 3 are small enough.
    static func wholeGrid(_ request: BoardRequest) -> BoardLayout? {
        guard request.definition.categories.count == 3, request.definition.itemCount == 3 else { return nil }
        return attempts(for: request).lazy
            .map { layout(request, fonts: $0.fonts, icons: $0.icons, showsTitles: true) }
            .first { !$0.scrollsAcross && !$0.scrollsDown && $0.geometry.square.width >= 44 }
    }

    /// How many squares show at once, across and down.
    private var squaresInView: (columns: CGFloat, rows: CGFloat) {
        (viewport.width / geometry.square.width, viewport.height / geometry.square.height)
    }

    private static func attempts(for request: BoardRequest) -> [(fonts: BoardFonts, icons: Bool)] {
        let side = min(BoardFonts.largest, 15 * request.textScale)
        let head = min(BoardFonts.largest, 13 * request.textScale)
        var tries: [(fonts: BoardFonts, icons: Bool)] = []
        if request.hasIcons { tries.append((BoardFonts(side: side, head: head), true)) }
        tries.append((BoardFonts(side: side, head: head), false))
        for size in [head, 20, 18, 16, 15, 14, 13] where size <= head && size < side {
            tries.append((BoardFonts(side: size, head: size), false))
        }
        return tries
    }

    private static func layout(_ request: BoardRequest, fonts: BoardFonts, icons: Bool,
                               showsTitles: Bool = false) -> BoardLayout {
        let definition = request.definition
        let count = CGFloat(definition.itemCount)
        let sideText = request.measurer(fonts.side)
        let headText = request.measurer(fonts.head)
        // Measured over the whole puzzle, so every section has the same sizes.
        let sideNames = names(in: definition, definition.rowCategories)

        let around = (icons ? sidePadding.before : slimBefore) + sidePadding.after + (icons ? iconSize + sidePadding.afterIcon : 0)
        let wrapped = BoardTextFitting.minimalWidth(for: sideNames, lines: 2, text: sideText)
        let mostWords = request.width * largestSideShare - around
        var words = min(wrapped, mostWords).rounded(.up)
        let titleBand = showsTitles ? headText.lineHeight + 4 : 0

        var room = max(0, request.width - titleBand - words - around - (icons ? rightMargin : slimMargin))
        let widest = widest(of: definition.itemCount)
        let across = count * CGFloat(request.columns.count)
        let share = (room / max(1, across)).rounded(.down)
        let width = min(widest, share >= narrowSquare ? share : smallestSquare.width)

        // Names stay on one line in room that the squares have no use for.
        let level = min(BoardTextFitting.minimalWidth(for: sideNames, lines: 1, text: sideText), mostWords)
        if level > words, width * across + level - words <= room {
            room -= level - words
            words = level
        }

        let sideLines = sideNames.map { BoardTextFitting.lineCount(of: $0, width: words, text: sideText) }.max() ?? 1
        let nameHeight = CGFloat(sideLines) * sideText.lineHeight + 2
        let isRoomy = request.rows.count == 1 && (definition.itemCount < 5 || request.textScale > 1.5)

        let heads = headings(definition, square: width, icons: icons, text: headText)
        let top = heads.height + titleBand
        let lowest = max(smallestSquare.height, nameHeight)
        let roomy = max(roomyRow, nameHeight)
        let down = count * CGFloat(request.rows.count)
        let height = isRoomy && top + roomy * down <= request.height ? roomy : lowest

        let geometry = BoardGeometry(definition: definition, rows: request.rows, columns: request.columns,
                                     square: CGSize(width: width, height: height))
        let viewport = CGSize(width: min(geometry.size.width, room),
                              height: rowsInView(request.height - top, row: height, all: geometry.size.height))
        return BoardLayout(geometry: geometry, fonts: fonts, showsIcons: icons, sideWidth: words + around,
                           sideTitleWidth: titleBand, headHeight: heads.height, headTitleHeight: titleBand,
                           turned: heads.turned, viewport: viewport)
    }

    /// The widest a square gets with so many items.
    static func widest(of items: Int) -> CGFloat { items < 5 ? widestSquareOfFew : widestSquare }

    /// The height the rows show in. When they scroll, the last one is cut near
    /// its middle, so it is plain that there is more below.
    private static func rowsInView(_ room: CGFloat, row: CGFloat, all: CGFloat) -> CGFloat {
        guard room < all else { return all }
        let whole = (room / row).rounded(.down)
        let part = room / row - whole
        let shown = part > 0.6 ? whole + 0.6 : part < 0.3 ? whole - 0.4 : whole + part
        return row * max(1, shown)
    }

    /// The height of the names across the top, and which categories' names
    /// have to be turned because one doesn't fit level on one line.
    private static func headings(_ definition: GridDefinition, square: CGFloat, icons: Bool,
                                 text: BoardTextMeasurer) -> (height: CGFloat, turned: Set<Int>) {
        let turned = Set(definition.columnCategories.filter { category in
            definition.categories[category].items.contains {
                BoardTextFitting.singleLineWidth(of: $0, text: text) > square - 2
            }
        })
        let level = text.lineHeight + (icons ? iconSize + 10 : 10)
        let lines = linesTurned(square: square, text: text)
        let upright = BoardTextFitting.minimalWidth(for: names(in: definition, Array(turned)), lines: lines, text: text)
        let height = turned.isEmpty ? level : max(level, min(longestTurnedName, upright) + turnedPadding)
        return (height.rounded(.up), turned)
    }

    static func names(in definition: GridDefinition, _ categories: [Int]) -> [String] {
        categories.filter(definition.categories.indices.contains).flatMap { definition.categories[$0].items }
    }

    /// How many lines a turned name can have in its column.
    static func linesTurned(square: CGFloat, text: BoardTextMeasurer) -> Int { max(1, Int((square - 2) / text.lineHeight)) }
}
