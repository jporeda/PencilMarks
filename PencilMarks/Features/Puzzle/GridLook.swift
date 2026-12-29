// How the parts beside the squares are drawn: the letters, lines and angles that belong to one layout.

import SwiftUI

/// How titles and names look at rest in one layout, of one section or of the whole grid.
struct GridLook: Equatable {
    struct Title: Equatable {
        var letters: CGFloat
        var lines: Int
        var height: CGFloat
    }

    /// The names of one category at one edge.
    enum Name: Equatable {
        /// Along a lean, in letters of a size and on so many lines at most. Long names shrink to a share of it.
        case leaning(NameLean, letters: CGFloat, lines: Int, leastScale: CGFloat)
        /// Level beside the rows of the whole grid.
        case level(CGSize, letters: CGFloat, lines: Int)
        /// As one section shows a name that doesn't lean, with its icon or as one.
        case board(BoardName.Style)
    }

    /// Nil where they don't show.
    var title: Title?
    /// The names of each category that has any: by its number at the side, and on top.
    var side: [Int: Name] = [:]
    var top: [Int: Name] = [:]
    /// The size of the icons at the squares, where they have a room of their own.
    var tile: CGFloat?

    init(_ layout: LabeledGridLayout, of definition: GridDefinition) {
        if layout.labels.contains(.titles) { title = Title(letters: layout.titleSize, lines: layout.titleLines, height: layout.titleBand) }
        if layout.labels.contains(.icons) { tile = layout.tile }
        guard layout.labels.contains(.names) else { return }
        let side: Name = layout.sideLean.map { .leaning($0, letters: layout.fontSize, lines: layout.sideLines, leastScale: 0.5) }
            ?? .level(CGSize(width: layout.names.side, height: layout.row), letters: layout.fontSize, lines: layout.sideLines)
        for category in definition.rowCategories { self.side[category] = side }
        if let lean = layout.lean {
            for category in definition.columnCategories { top[category] = .leaning(lean, letters: layout.fontSize, lines: 1, leastScale: 0.5) }
        }
    }

    init(_ layout: BoardLayout) {
        if layout.sideTitleWidth > 0 { title = Title(letters: layout.fonts.head, lines: 1, height: layout.sideTitleWidth) }
        if layout.showsOnlyIcons {
            tile = layout.largeIcon
            return
        }
        if layout.sideLean != nil, layout.showsIcons { tile = BoardLayout.iconSize }
        for category in layout.geometry.rows {
            side[category] = layout.sideLean.map { .leaning($0, letters: layout.fonts.side, lines: 2, leastScale: 0.6) }
                ?? .board(layout.style(.side))
        }
        let lines = BoardLayout.linesTurned(square: layout.geometry.square.width, text: BoardFonts.measurer(size: layout.fonts.head))
        for category in layout.geometry.columns {
            let lean = layout.turned.contains(category) ? layout.lean : nil
            top[category] = lean.map { .leaning($0, letters: layout.fonts.head, lines: lines, leastScale: 0.6) }
                ?? .board(layout.style(.top))
        }
    }

    func names(_ edge: NameLean.Edge) -> [Int: Name] { edge == .top ? top : side }

    /// The same, with what is missing drawn as in the look before it: it fades out as it was.
    func after(_ before: GridLook) -> GridLook {
        var look = self
        look.title = title ?? before.title
        look.tile = tile ?? before.tile
        // The names of a category that is out of view keep their look too.
        look.side = before.side.merging(side) { $1 }
        look.top = before.top.merging(top) { $1 }
        return look
    }
}

/// The two looks that take turns. The one that comes fades in over the one that goes, wherever they differ
/// in more than their size and angle.
struct GridLooks: Equatable {
    private(set) var pair: [GridLook]
    /// The one of the two that shows at rest.
    private(set) var turn = 0

    init(_ look: GridLook) { pair = [look, look] }

    var now: GridLook { pair[turn] }

    /// Goes to another look. Turning back halfway fades back to the look before.
    mutating func show(_ look: GridLook) {
        let look = look.after(now)
        guard look != now else { return }
        turn = 1 - turn
        pair[turn] = look
    }
}

/// Keeps the looks from one drawing of the screen to the next.
@MainActor
final class GridLookCache {
    private var looks: GridLooks?

    func showing(_ look: GridLook) -> GridLooks {
        var looks = looks ?? GridLooks(look)
        looks.show(look)
        self.looks = looks
        return looks
    }
}
