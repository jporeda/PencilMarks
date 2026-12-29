// Where the grid is at rest: one section, the whole grid, or all of it in view while a section is chosen.

import SwiftUI

/// One place and look of the grid for the picture to be in, or to go to.
struct GridPose {
    var look: GridLook
    var moment: GridMoment
    /// The squares go on past the edges of what shows, which one section draws as open sides.
    var openSides: Axis.Set = []

    /// The whole grid, slid so that a square is at its top left.
    /// - Parameters:
    ///   - bottom: Where the grid ends in the column of the puzzle's screen.
    ///   - width: The width of that column.
    init(whole layout: LabeledGridLayout, view: CGSize, first: CGPoint, bottom: CGFloat, width: CGFloat, of definition: GridDefinition) {
        look = GridLook(layout, of: definition)
        moment = GridMoment()
        moment.square = CGSize(width: layout.square, height: layout.row)
        moment.titles = Bands(side: layout.titleBand, top: layout.titleBand)
        moment.names = layout.names
        moment.icons = Bands(side: layout.iconBand, top: layout.iconBand)
        moment.view = view
        moment.first = first
        moment.origin = CGPoint(x: (width - layout.left - view.width) / 2, y: bottom - layout.head - view.height)
        let slides = layout.squares.width > view.width + 1 || layout.squares.height > view.height + 1
        moment.bleed = slides ? 0 : BoardSquares.bleed
        let icons: CGFloat = layout.labels.contains(.icons) ? 1 : 0
        moment.iconShares = Bands(side: icons, top: icons)
        moment.titleShare = layout.labels.contains(.titles) ? 1 : 0
        moment.nameShare = layout.labels.contains(.names) ? 1 : 0
    }

    /// One section, or the whole of the smallest grids.
    init(section layout: BoardLayout, offset: CGPoint, bottom: CGFloat, width: CGFloat, of definition: GridDefinition) {
        look = GridLook(layout)
        openSides = layout.scrolling
        moment = GridMoment()
        moment.square = layout.geometry.square
        moment.titles = Bands(side: layout.sideTitleWidth, top: layout.headTitleHeight)
        moment.names = Bands(side: layout.sideWidth - layout.sideStraight, top: layout.headHeight)
        moment.icons = Bands(side: layout.sideStraight, top: 0)
        moment.view = layout.viewport
        // The section is where it is among all of them.
        let count = CGFloat(definition.itemCount)
        let row = layout.geometry.rows.first.flatMap { definition.rowCategories.firstIndex(of: $0) } ?? 0
        let column = layout.geometry.columns.first.flatMap { definition.columnCategories.firstIndex(of: $0) } ?? 0
        moment.first = CGPoint(x: CGFloat(column) * count + offset.x / layout.geometry.square.width, y: CGFloat(row) * count + offset.y / layout.geometry.square.height)
        moment.origin = CGPoint(x: (width - layout.size.width) / 2, y: bottom - layout.size.height)
        moment.bleed = layout.scrolling.isEmpty ? BoardSquares.bleed : 0
        moment.iconShares = Bands(side: layout.sideStraight > 0 ? 1 : 0, top: 0)
        moment.titleShare = layout.sideTitleWidth > 0 ? 1 : 0
        moment.nameShare = 1
        if layout.showsOnlyIcons {
            moment.names = Bands(side: 0, top: 0)
            moment.icons = Bands(side: layout.sideWidth, top: layout.headHeight)
            moment.iconShares = Bands(side: 1, top: 1)
            moment.nameShare = 0
        }
    }

    /// The numbers for these looks. What doesn't show keeps the letters and angle it fades out with.
    func moment(in looks: GridLooks) -> GridMoment {
        var moment = moment
        let look = looks.now
        moment.turn = CGFloat(looks.turn)
        if let title = look.title { (moment.titleLetters, moment.titleHeight) = (title.letters, title.height) }
        if let tile = look.tile { moment.tile = tile }
        for edge in [NameLean.Edge.side, .top] {
            // The names in view decide, and with none the ones that were.
            let shown = self.look.names(edge).first?.value ?? look.names(edge).first?.value
            switch shown {
            case let .leaning(lean, letters, _, _): moment.set(edge, lean: lean.degrees, end: lean.end, letters: letters)
            case let .level(_, letters, _): moment.set(edge, lean: 0, end: LabeledGridLayout.aroundNames / 2, letters: letters)
            case let .board(style): moment.set(edge, lean: 0, end: 0, letters: style.fontSize)
            case nil: break
            }
        }
        return moment
    }
}

private extension GridMoment {
    mutating func set(_ edge: NameLean.Edge, lean: CGFloat, end: CGFloat, letters: CGFloat) {
        let path: WritableKeyPath<Bands, CGFloat> = edge == .side ? \.side : \.top
        self.lean[keyPath: path] = lean
        self.end[keyPath: path] = end
        self.letters[keyPath: path] = letters
    }
}
