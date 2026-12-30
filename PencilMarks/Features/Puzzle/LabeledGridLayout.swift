// The sizes of the whole grid, which always fits its room, and where its
// titles are. Pure maths.

import CoreGraphics

/// Squares, and the titles, names and icons that are on, each at one size at both edges.
/// Icons are next to the squares, names beside those and titles outermost.
struct LabeledGridLayout: Equatable {
    let labels: WholeGridLabels
    /// The width of one square.
    var square: CGFloat
    /// The height of one square: as much as fills the page, however wide it is.
    var row: CGFloat = 0
    /// The size of the names at the side; 0 without names.
    var fontSize: CGFloat
    /// The size of the names across the top. In a large puzzle it is smaller, as columns are narrower than rows are high.
    var headSize: CGFloat
    /// The room for the names, which is their length; 0 without them.
    var names: Bands
    /// The room for the icons at both edges; 0 without them.
    var iconBand: CGFloat
    /// How the names across the top lean, if there are any.
    private(set) var lean: NameLean?
    /// How the names at the side lean. Nil when they are level.
    private(set) var sideLean: NameLean?
    /// The room above the squares when the names there are upright.
    private var uprightHead: CGFloat = 0
    /// How many lines a name at the side can take.
    private(set) var sideLines = 1
    var titleSize: CGFloat
    var titleLines: Int
    /// The room for the category names; 0 without them.
    var titleBand: CGFloat
    let itemCount: Int
    let columns: Int

    static let usualFont: CGFloat = 13
    static let leastFont: CGFloat = 11
    private static let largestSquare: CGFloat = 80
    /// The smallest square that is easy to hit. A puzzle too large for it has smaller ones, and Zoom to play in.
    static let leastSquare: CGFloat = 14
    private static let usualTile: CGFloat = 28
    private static let aroundIcons: CGFloat = 6
    /// Less of an angle at the side hardly looks like leaning.
    static let plainAngle: CGFloat = 20
    /// The share of the page's width that names at the side of a large puzzle leave to the squares by getting smaller, down to `smallFont`.
    private static let largestBand: CGFloat = 0.22
    private static let smallFont: CGFloat = 9
    /// The smallest names at the side, and the smallest titles, of a large puzzle.
    private static let smallestFont: CGFloat = 7
    /// Titles with a word that is wider than a narrow section even at that size.
    private static let smallestTitle: CGFloat = 4
    /// The clear space at the two ends of a name together.
    static let aroundNames: CGFloat = 8
    /// How much wider names on two lines have to make the squares.
    static let leastGain: CGFloat = 0.5

    /// The room between the titles and the squares.
    var band: Bands { Bands(side: names.side + iconBand, top: names.top + iconBand) }
    /// The size of one section.
    var part: CGSize { CGSize(width: square * CGFloat(itemCount), height: row * CGFloat(itemCount)) }
    /// The room at the left of the squares.
    var left: CGFloat { titleBand + band.side }
    /// The room above the squares.
    var head: CGFloat { titleBand + band.top }
    /// The size of all the squares.
    var squares: CGSize { CGSize(width: part.width * CGFloat(columns), height: part.height * CGFloat(columns)) }
    /// The height of everything with squares as high as they are wide and names upright, so that
    /// what leaning saves goes to the squares and nowhere else.
    var leastHeight: CGFloat { uprightHead + square * CGFloat(itemCount * columns) }
    var tile: CGFloat { iconBand > 0 ? iconBand - Self.aroundIcons : min(Self.usualTile, square - 1) }

    /// `sideAngle` is the angle decided for this puzzle, which names at the side have as far as it fits. It is the
    /// same with and without titles and icons, so that names don't change their look when those go on or off.
    init(definition: GridDefinition, labels: WholeGridLabels, page: CGSize, textScale: CGFloat,
         angles: NameAngles = .best, sideAngle: CGFloat? = nil) {
        let sizes = Sizes(definition: definition, labels: labels, textScale: textScale)
        let wish = angles.side ?? sideAngle ?? NameLean.bestAtSide
        self = sizes.fitting(page, angles, wish: wish) ?? sizes.small(in: page, angles, wish: wish)
    }

    /// The same with rows that fill the page. The names across the top lean as far as asked, if there are any.
    private func filling(_ page: CGSize, _ angles: NameAngles) -> LabeledGridLayout {
        var layout = self
        layout.uprightHead = head
        if labels.contains(.names) { layout.lean(angles) }
        layout.row = max(1, Self.down((page.height - layout.head) / CGFloat(itemCount * columns)))
        return layout
    }

    /// Lets the names across the top lean, which makes their band lower.
    private mutating func lean(_ angles: NameAngles) {
        let names = NameLean.Names(longest: self.names.top - Self.aroundNames, font: BoardFonts.lean(size: headSize), square: square,
                                   height: self.names.top, padding: Self.aroundNames)
        // The corner over the side has nothing but the first names of the side, which stay under these.
        let lean = NameLean(angles.top ?? NameLean.bestAtTop, names: names, mayGrow: angles.top != nil) { overhang, _ in overhang <= left }
        self.names.top = lean.height
        self.lean = lean
    }

    /// The same page with the names at the side leaning as far as there is room, which makes their band narrower
    /// and the squares wider. `longest` is a name's longest line, on `lines` lines, and `sized` gives the squares
    /// their size beside a band. Nil when there is no room to lean, or nothing to gain.
    private func leaningSide(_ page: CGSize, _ angles: NameAngles, wish most: CGFloat, longest: CGFloat, lines: Int, sized: (LabeledGridLayout) -> LabeledGridLayout?) -> LabeledGridLayout? {
        guard labels.contains(.names) else { return nil }
        // Nil where level names would need smaller letters.
        let level = sized(self)?.filling(page, angles), font = BoardFonts.lean(size: fontSize)
        let highest = level.map { $0.row + 1 } ?? page.height / CGFloat(itemCount * columns)
        var wish = most + 1
        while wish > 1 {
            wish -= 1
            if wish < 1 { break }
            func lean(row: CGFloat, corner: CGFloat) -> NameLean {
                let names = NameLean.Names(longest: longest, lines: lines, font: font, square: row, height: longest + Self.aroundNames,
                                           padding: Self.aroundNames, between: NameLean.between)
                return NameLean(wish, edge: .side, names: names, mayGrow: angles.side != nil) { overhang, _ in overhang <= corner }
            }
            // The most the rows and the corner can be: a quick way past angles there is no room for.
            let first = lean(row: highest, corner: head)
            guard first.degrees == wish else {
                // There is no room for any angle in between.
                wish -= max(0, (wish - first.degrees).rounded(.up) - 1)
                continue
            }
            var layout = self
            layout.sideLines = lines
            layout.names.side = first.height
            // Less of an angle only makes the band wider.
            guard let filled = sized(layout)?.filling(page, angles), let top = filled.lean else { return nil }
            // The names on top lean as far as beside level ones, and those at the side stay under them.
            guard top.degrees >= level?.lean?.degrees ?? 0, top.degrees + wish <= 90 else { continue }
            let last = lean(row: filled.row, corner: filled.head)
            guard last == first else { continue }
            var leaning = filled
            leaning.sideLean = last
            return leaning
        }
        return nil
    }

    /// Rounded down to a pixel of the sharpest screens.
    private static func down(_ length: CGFloat) -> CGFloat { (length * 3).rounded(.down) / 3 }

    private init(labels: WholeGridLabels, square: CGFloat = 0, fontSize: CGFloat, names: Bands, iconBand: CGFloat, title: (size: CGFloat, lines: Int, band: CGFloat),
                 itemCount: Int, columns: Int) {
        self.labels = labels
        self.square = square
        self.fontSize = fontSize
        headSize = fontSize
        self.names = names
        self.iconBand = iconBand
        titleSize = title.size
        titleLines = title.lines
        titleBand = title.band
        self.itemCount = itemCount
        self.columns = columns
    }

    // MARK: Places

    /// Where every section and square is.
    func geometry(of definition: GridDefinition) -> BoardGeometry {
        BoardGeometry(definition: definition, rows: definition.rowCategories, columns: definition.columnCategories,
                      square: CGSize(width: square, height: row))
    }

    /// The middle of a title along its edge: the middle of the part of its
    /// section that is in view, but never outside the section.
    static func titleMiddle(at index: Int, part: CGFloat, length: CGFloat, offset: CGFloat, room: CGFloat) -> CGFloat {
        let start = part * CGFloat(index) - offset, end = start + part
        let half = min(length, part) / 2
        let middle = (max(start, 0) + min(end, room)) / 2
        return min(max(middle, start + half), end - half)
    }

    /// The largest size at which names fit a width on one line, or else on two; the smallest
    /// on as many as they need when neither fits.
    static func fitting(_ names: [String], width: CGFloat) -> (size: CGFloat, lines: Int) {
        for lines in 1...2 {
            for size in stride(from: usualFont, through: leastFont, by: -1)
            where BoardTextFitting.minimalWidth(for: names, lines: lines, text: BoardFonts.measurer(size: size)) <= width {
                return (size, lines)
            }
        }
        return (leastFont, 2)
    }

    /// How far the names at the side lean.
    private static func degrees(_ layout: LabeledGridLayout) -> CGFloat { layout.sideLean?.degrees ?? 0 }

    // MARK: Sizes

    /// Tries sizes for one puzzle.
    private struct Sizes {
        let definition: GridDefinition
        let labels: WholeGridLabels
        let textScale: CGFloat

        private var items: Int { max(1, definition.itemCount) }
        private var columns: Int { max(1, definition.columnCategories.count) }
        private var iconScale: CGFloat { min(textScale, 1.7) }

        /// The largest squares that are easy to hit, with names of a usual size beside them. Nil when
        /// the puzzle is too large for that.
        func fitting(_ page: CGSize, _ angles: NameAngles, wish: CGFloat) -> LabeledGridLayout? {
            let width = page.width
            func layout(font: CGFloat, sideLines: Int = 1, leans: Bool = false, tile: CGFloat = usualTile) -> LabeledGridLayout? {
                for lines in 1...2 {
                    var layout = LabeledGridLayout(labels: labels, fontSize: font, names: nameBands(font: font), iconBand: iconBand(largestSquare, tile),
                                                   title: title(lines: lines, size: titleSize), itemCount: items,
                                                   columns: columns)
                    if sideLines > 1 {
                        layout.sideLines = sideLines
                        layout.names.side = wrappedBand(font: font, lines: sideLines)
                    }
                    func sized(_ layout: LabeledGridLayout) -> LabeledGridLayout? {
                        var layout = layout
                        layout.square = square(width, layout, tile)
                        layout.iconBand = iconBand(layout.square, tile)
                        guard layout.square >= least(font: font), let title = fittingTitle(side: layout.part.width, lines: lines) else { return nil }
                        (layout.titleSize, layout.titleLines) = (title, lines)
                        return layout
                    }
                    let found = leans ? layout.leaningSide(page, angles, wish: wish, longest: layout.names.side - aroundNames, lines: sideLines, sized: sized)
                        : sized(layout)?.filling(page, angles)
                    if let found, found.row >= least(font: font) { return found }
                }
                return nil
            }
            guard labels.contains(.names) else { return layout(font: 0) }
            let fonts = [usualFont, 12, leastFont].map { min(BoardFonts.largest, $0 * textScale) }
            guard let level = level(fonts, in: page, layout: { layout(font: $0, sideLines: $1) }) else { return nil }
            // The icons are no larger than beside level names: in wider squares they would grow, and make the rows lower.
            func leaning(_ fonts: [CGFloat]) -> [LabeledGridLayout] {
                fonts.flatMap { font in [1, 2].compactMap { layout(font: font, sideLines: $0, leans: true, tile: level.tile) } }
            }
            let large = fonts.filter { $0 >= level.fontSize }
            if angles.side != nil {
                // The angle that was asked for, however wide its band is.
                return leaning(large).max { ($0.sideLean?.degrees ?? 0, $0.square) < ($1.sideLean?.degrees ?? 0, $1.square) } ?? level
            }
            let usual = Self.best(leaning(large), beside: level, wish: wish)
            if degrees(usual) >= min(wish, plainAngle) { return usual }
            // Letters a little smaller than beside level names, where only those can lean plainly.
            return fonts.lazy.filter { $0 < level.fontSize }.map { Self.best(leaning([$0]), beside: level, wish: wish) }
                .first { degrees($0) >= min(wish, plainAngle) } ?? usual
        }

        /// The layout whose names lean as wished, or at least plainly, with the widest squares: on one line unless two
        /// make them wider. No square is smaller than beside level names.
        private static func best(_ leaning: [LabeledGridLayout], beside level: LabeledGridLayout, wish: CGFloat) -> LabeledGridLayout {
            let good = leaning.filter { $0.square >= level.square && $0.row >= level.row }
            let enough = min(good.map(degrees).max() ?? 0, wish < NameLean.bestAtSide ? wish : plainAngle)
            let plain = good.filter { degrees($0) >= enough }, widest = plain.map(\.square).max() ?? 0
            return plain.first { $0.square >= widest - ($0.sideLines > 1 ? 0 : leastGain) } ?? level
        }

        /// Level names at the side, on one line or two.
        private func level(_ fonts: [CGFloat], in page: CGSize, layout: @escaping (_ font: CGFloat, _ lines: Int) -> LabeledGridLayout?) -> LabeledGridLayout? {
            let plain = fonts.lazy.compactMap { layout($0, 1) }.first
            let wrapped = fonts.lazy.compactMap { layout($0, 2) }
            func lines(_ layout: LabeledGridLayout) -> CGFloat { BoardFonts.measurer(size: layout.fontSize).lineHeight * 2 }
            // Names of several words at the side take two lines where that makes the squares wider, or keeps
            // them all in view, in letters no smaller than on one line.
            let clear = wrapped.first {
                $0.fontSize >= plain?.fontSize ?? 0 && $0.row >= lines($0) + NameLean.between && $0.square >= (plain?.square ?? 0) + leastGain
            }
            if let clear { return clear }
            // With less space between them only where the squares get much wider.
            let close = wrapped.first { (page.height - $0.uprightHead) / CGFloat(items * columns) >= lines($0) }
            guard let close, close.square > (plain?.square ?? 0) * 1.1 else { return plain }
            return close
        }

        /// Every section in the page however many there are, with squares and letters as small as that takes.
        /// The names at the side have the largest letters their rows are high enough for, and those on top the largest their columns are wide enough for.
        func small(in page: CGSize, _ angles: NameAngles, wish: CGFloat) -> LabeledGridLayout {
            func sized(_ layout: LabeledGridLayout) -> LabeledGridLayout { shrunk(layout, to: page.width, angles) }
            func upright(font: CGFloat) -> LabeledGridLayout {
                LabeledGridLayout(labels: labels, fontSize: font, names: nameBands(font: font), iconBand: 0, title: title(lines: 1, size: titleSize),
                                  itemCount: items, columns: columns)
            }
            guard labels.contains(.names) else { return sized(upright(font: 0)).filling(page, angles) }
            let fonts = Array(stride(from: min(BoardFonts.largest, usualFont * textScale), through: smallestFont, by: -0.5))
            // The names leave most of the width to the squares.
            func leavesRoom(_ layout: LabeledGridLayout) -> Bool { layout.names.side <= page.width * largestBand || layout.fontSize <= smallFont }
            let leaning = fonts.lazy.compactMap { font -> LabeledGridLayout? in
                let start = upright(font: font)
                return start.leaningSide(page, angles, wish: wish, longest: start.names.side - aroundNames, lines: 1, sized: sized)
            }
            if wish > 0, let found = leaning.first(where: { degrees($0) >= min(wish, plainAngle) && leavesRoom($0) }) { return found }
            let level = fonts.lazy.map { sized(upright(font: $0)).filling(page, angles) }
            return level.first { $0.row >= BoardFonts.measurer(size: $0.fontSize).lineHeight && leavesRoom($0) }
                ?? sized(upright(font: smallestFont)).filling(page, angles)
        }

        /// The widest squares beside the names at the side, with titles and names on top that fit those.
        private func shrunk(_ start: LabeledGridLayout, to width: CGFloat, _ angles: NameAngles) -> LabeledGridLayout {
            var layout = start
            // Titles are on two lines only where they can't be read on one, and small only where they need more than two.
            for (lines, least) in [(1, LabeledGridLayout.leastFont), (2, LabeledGridLayout.leastFont), (1, smallestFont), (2, smallestFont), (2, smallestTitle)] {
                (layout.titleSize, layout.titleLines, layout.titleBand) = title(lines: lines, size: titleSize)
                // The most room icons can take. Smaller squares then have smaller ones, and get the rest.
                layout.iconBand = iconBand(largestSquare)
                layout.square = max(1, square(width, layout, usualTile))
                let size = fittingTitle(side: layout.part.width, lines: lines, least: least)
                layout.titleSize = size ?? smallestTitle
                if size != nil { break }
            }
            layout.iconBand = max(0, iconBand(layout.square))
            guard labels.contains(.names) else { return layout }
            // Names on top lean by the usual angle, or less where that was chosen. More would need smaller letters.
            let across = layout.square * cos(min(angles.top ?? NameLean.bestAtTop, NameLean.bestAtTop) * .pi / 180)
            layout.headSize = stride(from: layout.fontSize, through: 4, by: -0.25).first { size in
                let font = BoardFonts.lean(size: size)
                return font.above + font.below + 1 <= across
            } ?? 4
            layout.names.top = nameBand(definition.columnCategories, font: layout.headSize)
            return layout
        }

        private func square(_ width: CGFloat, _ layout: LabeledGridLayout, _ tile: CGFloat) -> CGFloat {
            let count = CGFloat(items * columns)
            var square = min(largestSquare, down((width - layout.left) / count))
            guard labels.contains(.icons) else { return square }
            // Smaller squares have smaller icons, which leave more room.
            let step: CGFloat = 1 / 3
            while square + step <= largestSquare,
                  (square + step) * count + layout.titleBand + layout.names.side + iconBand(square + step, tile) <= width { square += step }
            return square
        }

        private func least(font: CGFloat) -> CGFloat {
            max(leastSquare * (labels.contains(.icons) ? iconScale : 1), labels.contains(.names) ? BoardFonts.measurer(size: font).lineHeight : 0)
        }

        private func longest(_ bands: Bands) -> CGFloat { max(bands.side, bands.top) }

        /// The room for icons, which are no larger than the squares or than `most`.
        private func iconBand(_ square: CGFloat, _ most: CGFloat = usualTile) -> CGFloat { labels.contains(.icons) ? min(most, square - 1) + aroundIcons : 0 }

        private func nameBands(font: CGFloat) -> Bands {
            Bands(side: nameBand(definition.rowCategories, font: font), top: nameBand(definition.columnCategories, font: font))
        }

        private func nameBand(_ categories: [Int], font: CGFloat) -> CGFloat {
            guard labels.contains(.names) else { return 0 }
            let text = BoardFonts.measurer(size: font)
            // A name of over 20 characters may be drawn a little smaller.
            let widths = categories.flatMap { definition.categories[$0].items }
                .map { BoardTextFitting.singleLineWidth(of: $0, text: text) * ($0.count > 20 ? 0.6 : 1) }
            return (widths.max() ?? 0).rounded(.up) + aroundNames
        }

        /// The room at the side for names of up to so many lines, with no word broken.
        private func wrappedBand(font: CGFloat, lines: Int) -> CGFloat {
            let names = definition.rowCategories.flatMap { definition.categories[$0].items }
            return BoardTextFitting.minimalWidth(for: names, lines: lines, text: BoardFonts.measurer(size: font)) + aroundNames
        }

        private var titleSize: CGFloat { min(BoardFonts.largest, usualFont * textScale) }

        private func title(lines: Int, size: CGFloat) -> (size: CGFloat, lines: Int, band: CGFloat) {
            (size, lines, labels.contains(.titles) ? BoardFonts.measurer(size: titleSize).lineHeight * CGFloat(lines) + 2 : 0)
        }

        /// The largest size at which every title fits a section's side without breaking a word.
        private func fittingTitle(side: CGFloat, lines: Int, least: CGFloat = leastFont) -> CGFloat? {
            guard labels.contains(.titles) else { return titleSize }
            let names = (definition.rowCategories + definition.columnCategories).map { definition.categories[$0].name }
            return stride(from: titleSize, through: least, by: -1).first { size in
                BoardTextFitting.minimalWidth(for: names, lines: lines, text: BoardFonts.measurer(size: size)) <= side - 4
            }
        }
    }
}
