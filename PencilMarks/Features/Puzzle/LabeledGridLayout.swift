// The sizes of the whole grid: whether it fits its room or slides, and
// where its titles are. Pure maths.

import CoreGraphics

/// The room for something down the side and across the top.
struct Bands: Equatable {
    var side: CGFloat
    var top: CGFloat
}

/// Squares, and the titles, names and icons that are on, each at one size at both edges.
/// Icons are next to the squares, names beside those and titles outermost.
struct LabeledGridLayout: Equatable {
    let labels: WholeGridLabels
    /// The width of one square.
    var square: CGFloat
    /// The height of one square: as much as fills the page, however wide it is.
    var row: CGFloat = 0
    /// The size of the names; 0 without names.
    var fontSize: CGFloat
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
    /// The smallest square a finger is asked to hit when the whole grid is in view.
    static let leastSquare: CGFloat = 14
    /// A square of a grid that slides anyway.
    private static let slidingSquare: CGFloat = 22
    private static let usualTile: CGFloat = 28
    private static let aroundIcons: CGFloat = 6
    /// Less of an angle at the side hardly looks like leaning.
    static let plainAngle: CGFloat = 20
    /// The part of the page a name may take when the grid slides.
    private static let largestBand: CGFloat = 0.45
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
        self = sizes.fitting(page, angles, wish: wish) ?? sizes.sliding(in: page).leaning(page, angles, wish: wish)
    }

    /// The same with squares that fill the page: all of them, or as many whole ones as are in view of a
    /// grid that slides, none narrower than `least`. The names across the top lean as far as asked, if there are any.
    private func filling(_ page: CGSize, _ angles: NameAngles, least: CGFloat = 0) -> LabeledGridLayout {
        var layout = self
        let count = itemCount * columns
        func inView(_ length: CGFloat) -> CGFloat { CGFloat(min(count, max(1, Int(length / square + 0.001)))) }
        layout.uprightHead = head
        // As many rows as with upright names, so that leaning makes them higher.
        let rows = inView(page.height - head)
        if left + squares.width > page.width + 0.5 {
            let room = page.width - left, most = least > 0 ? (room / least + 0.001).rounded(.down) : .infinity
            layout.square = max(square, Self.down(room / max(1, min(inView(room), most))))
        }
        if labels.contains(.names) { layout.lean(angles) }
        layout.row = max(1, Self.down((page.height - layout.head) / rows))
        return layout
    }

    /// Lets the names across the top lean, which makes their band lower.
    private mutating func lean(_ angles: NameAngles) {
        let names = NameLean.Names(longest: self.names.top - Self.aroundNames, font: BoardFonts.lean(size: fontSize), square: square,
                                   height: self.names.top, padding: Self.aroundNames)
        // The corner over the side has nothing but the first names of the side, which stay under these.
        let lean = NameLean(angles.top ?? NameLean.bestAtTop, names: names, mayGrow: angles.top != nil) { overhang, _ in overhang <= left }
        self.names.top = lean.height
        self.lean = lean
    }

    /// The same page with the names at the side leaning as far as there is room, which makes their band narrower
    /// and the squares wider. `longest` is a name's longest line, on `lines` lines, and `sized` gives the squares
    /// their size beside a band. Nil when there is no room to lean, or nothing to gain.
    private func leaningSide(_ page: CGSize, _ angles: NameAngles, wish most: CGFloat, longest: CGFloat, lines: Int, least: CGFloat = 0, sized: (LabeledGridLayout) -> LabeledGridLayout?) -> LabeledGridLayout? {
        guard labels.contains(.names) else { return nil }
        // Nil where level names would need smaller letters.
        let level = sized(self)?.filling(page, angles), font = BoardFonts.lean(size: fontSize)
        let highest = level.map { $0.row + 1 } ?? page.height / CGFloat(itemCount * columns)
        for wish in stride(from: most, through: 1, by: -1) {
            func lean(row: CGFloat, corner: CGFloat) -> NameLean {
                let names = NameLean.Names(longest: longest, lines: lines, font: font, square: row, height: longest + Self.aroundNames,
                                           padding: Self.aroundNames, between: NameLean.between)
                return NameLean(wish, edge: .side, names: names, mayGrow: angles.side != nil) { overhang, _ in overhang <= corner }
            }
            // The most the rows and the corner can be: a quick way past angles there is no room for.
            let first = lean(row: highest, corner: head)
            guard first.degrees == wish else { continue }
            var layout = self
            layout.sideLines = lines
            layout.names.side = first.height
            // Less of an angle only makes the band wider.
            guard let filled = sized(layout)?.filling(page, angles, least: least), let top = filled.lean else { return nil }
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

    /// A grid that slides, with names that lean on both edges. Its squares are no smaller than beside level
    /// names, and what is left goes to more of them.
    private func leaning(_ page: CGSize, _ angles: NameAngles, wish: CGFloat) -> LabeledGridLayout {
        let level = filling(page, angles)
        return leaningSide(page, angles, wish: wish, longest: names.side - Self.aroundNames, lines: 1, least: level.square) { $0 } ?? level
    }

    /// The same grid with every section in view, however small its squares, and at most titles beside it.
    static func everySection(of definition: GridDefinition, page: CGSize, hasTitles: Bool = true) -> LabeledGridLayout {
        Sizes(definition: definition, labels: hasTitles ? .titles : [], textScale: 1).everySection(in: page)
    }

    /// Rounded down to a pixel of the sharpest screens.
    private static func down(_ length: CGFloat) -> CGFloat { (length * 3).rounded(.down) / 3 }

    private init(labels: WholeGridLabels, square: CGFloat, fontSize: CGFloat, names: Bands, iconBand: CGFloat, title: (size: CGFloat, lines: Int, band: CGFloat),
                 itemCount: Int, columns: Int) {
        self.labels = labels
        self.square = square
        self.fontSize = fontSize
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

    /// How much of the squares shows in a room: only whole ones, so no name
    /// at the edge is cut in half before the squares slide.
    func view(in room: CGSize) -> CGSize {
        func whole(_ length: CGFloat, _ square: CGFloat, _ all: CGFloat) -> CGFloat {
            let squares = (length / square + 0.001).rounded(.down) * square
            // All of them, though sums of measured sizes differ in their last digits.
            return squares > all - 0.5 ? all : max(0, squares)
        }
        return CGSize(width: whole(room.width - left, square, squares.width),
                      height: whole(room.height - head, row, squares.height))
    }

    /// Whether some squares are out of view.
    func slides(in view: CGSize) -> Bool { squares.width > view.width || squares.height > view.height }

    /// The part of a section's edge that is in view, from `start` to `end`: all of it opens the section's
    /// category when there are only titles. Nil when none is.
    static func titleTarget(at index: Int, part: CGFloat, offset: CGFloat, room: CGFloat) -> (start: CGFloat, end: CGFloat)? {
        let start = max(0, part * CGFloat(index) - offset), end = min(room, part * CGFloat(index + 1) - offset)
        return end - start >= 1 ? (start, end) : nil
    }

    /// Whether a title shows: not while less of its section is in view than the title needs.
    /// `part` is the length of a section along the title's edge.
    static func showsTitle(at index: Int, part: CGFloat, length: CGFloat, offset: CGFloat, room: CGFloat) -> Bool {
        let start = part * CGFloat(index) - offset
        return min(start + part, room) - max(start, 0) >= min(length, part) - 1
    }

    /// The nearest place to slide to that isn't past the staircase's edge. With two sections
    /// or more in view each way it stops earlier, where every section can still be whole.
    func offsetOnSections(_ offset: CGPoint, view: CGSize) -> CGPoint {
        // Counted in sections, since they can be higher than wide.
        let across = offset.x / part.width, edge = CGFloat(columns - 1)
        let most = min(edge, max(edge - 1, edge + 2 - view.width / part.width - view.height / part.height))
        let past = across + offset.y / part.height - most
        guard past > 0 else { return offset }
        let x = min(max(0, across - past / 2), most)
        return CGPoint(x: x * part.width, y: (most - x) * part.height)
    }

    /// The row of the empty place beside the staircase that is most in view, for the map.
    /// The place's column is `columns` less its row.
    func mapRow(at offset: CGPoint, view: CGSize) -> Int? {
        func shown(_ row: Int) -> CGFloat {
            let place = CGRect(x: part.width * CGFloat(columns - row), y: part.height * CGFloat(row), width: part.width, height: part.height)
            let seen = place.intersection(CGRect(origin: offset, size: view))
            return seen.isNull ? 0 : seen.width * seen.height
        }
        guard columns > 1, let row = (1..<columns).max(by: { shown($0) < shown($1) }), shown(row) > 0 else { return nil }
        return row
    }

    /// The part of the map's place that is in view, so the map is never cut off at the edge.
    /// Nil where that is too small for a finger.
    func mapFrame(at offset: CGPoint, view: CGSize) -> CGRect? {
        guard let row = mapRow(at: offset, view: view) else { return nil }
        let place = CGRect(x: part.width * CGFloat(columns - row), y: part.height * CGFloat(row), width: part.width, height: part.height)
        let seen = place.intersection(CGRect(origin: offset, size: view))
        return min(seen.width, seen.height) >= 44 ? seen : nil
    }

    /// The nearest place to slide to with no square cut in half at the names.
    func wholeSquares(_ offset: CGPoint) -> CGPoint {
        CGPoint(x: (offset.x / square).rounded() * square, y: (offset.y / row).rounded() * row)
    }

    /// The middle of a title along its edge: the middle of the part of its
    /// section that is in view, but never outside the section.
    static func titleMiddle(at index: Int, part: CGFloat, length: CGFloat, offset: CGFloat, room: CGFloat) -> CGFloat {
        let start = part * CGFloat(index) - offset, end = start + part
        let half = min(length, part) / 2
        let middle = (max(start, 0) + min(end, room)) / 2
        return min(max(middle, start + half), end - half)
    }

    /// How far to slide so that a section is in view, moving no more than needed.
    static func offset(revealing frame: CGRect, in room: CGSize, of whole: CGSize, from now: CGPoint) -> CGPoint {
        func moved(_ now: CGFloat, _ low: CGFloat, _ high: CGFloat, _ room: CGFloat, _ whole: CGFloat) -> CGFloat {
            let wanted = high > now + room ? high - room : now
            return min(max(0, min(wanted, low)), max(0, whole - room))
        }
        return CGPoint(x: moved(now.x, frame.minX, frame.maxX, room.width, whole.width),
                       y: moved(now.y, frame.minY, frame.maxY, room.height, whole.height))
    }

    /// How much of a frame is in view, from 0 to 1.
    static func share(of frame: CGRect, shownAt offset: CGPoint, in room: CGSize) -> CGFloat {
        let seen = frame.intersection(CGRect(origin: offset, size: room))
        return seen.isNull || frame.isEmpty ? 0 : seen.width * seen.height / (frame.width * frame.height)
    }

    /// Where to slide to for the open section: nowhere while half of it or more is in view.
    static func offset(returningTo frame: CGRect, in room: CGSize, of whole: CGSize, from now: CGPoint) -> CGPoint {
        share(of: frame, shownAt: now, in: room) >= 0.5 ? now : offset(revealing: frame, in: room, of: whole, from: now)
    }

    /// Where to slide to for squares of one section: nowhere while they are all in view, or else to the
    /// section, and as far as the first of them where the section is larger than the room.
    static func offset(showing squares: [CGRect], of section: CGRect?, in room: CGSize, of whole: CGSize, from now: CGPoint) -> CGPoint {
        guard let first = squares.first, let section, squares.contains(where: { share(of: $0, shownAt: now, in: room) < 0.98 }) else { return now }
        let offset = offset(revealing: section, in: room, of: whole, from: now)
        return share(of: first, shownAt: offset, in: room) < 0.98 ? self.offset(revealing: first, in: room, of: whole, from: offset) : offset
    }

    /// The square at the top left of what is in view, counted from the first.
    func firstSquare(at offset: CGPoint) -> CGPoint {
        CGPoint(x: (offset.x / square).rounded(), y: (offset.y / row).rounded())
    }

    /// Where a square is at the top left, or as near to it as the squares go.
    func offset(ofFirst first: CGPoint, view: CGSize) -> CGPoint {
        CGPoint(x: min(first.x * square, max(0, squares.width - view.width)), y: min(first.y * row, max(0, squares.height - view.height)))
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

        /// The largest squares with everything in view, or nil when they
        /// would be too small to read beside.
        func fitting(_ page: CGSize, _ angles: NameAngles, wish: CGFloat) -> LabeledGridLayout? {
            let width = page.width
            func layout(font: CGFloat, sideLines: Int = 1, leans: Bool = false, tile: CGFloat = usualTile) -> LabeledGridLayout? {
                for lines in 1...2 {
                    var layout = LabeledGridLayout(labels: labels, square: 0, fontSize: font, names: nameBands(font: font), iconBand: iconBand(largestSquare, tile),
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
                    if let found { return found }
                }
                return nil
            }
            guard labels.contains(.names) else { return layout(font: 0) }
            let fonts = [usualFont, 12, leastFont].map { min(BoardFonts.largest, $0 * textScale) }
            // A grid that slides with level names keeps its larger squares and letters.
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

        /// Every section in the page.
        func everySection(in page: CGSize) -> LabeledGridLayout {
            let names = labels.contains(.titles) ? definition.categories.map(\.name) : []
            // The room beside a title of two lines, the most it can take.
            let most = title(lines: 2, size: titleSize).band
            let title = LabeledGridLayout.fitting(names, width: (page.width - most) / CGFloat(columns) - 4)
            var layout = LabeledGridLayout(labels: labels, square: 0, fontSize: 0, names: Bands(side: 0, top: 0), iconBand: 0,
                                           title: self.title(lines: title.lines, size: title.size), itemCount: items, columns: columns)
            layout.square = max(1, (page.width - layout.left) / CGFloat(items * columns))
            layout.row = max(1, (page.height - layout.head) / CGFloat(items * columns))
            return layout
        }

        /// Comfortable sizes, for a grid that is larger than the page.
        func sliding(in page: CGSize) -> LabeledGridLayout {
            var font: CGFloat = labels.contains(.names) ? min(BoardFonts.largest, usualFont * textScale) : 0
            let most = min(page.width, page.height) * largestBand
            while font > usualFont, longest(nameBands(font: font)) > most { font = max(usualFont, font - 1) }
            // Smaller still, rather than names with hardly any squares.
            func isTight(_ square: CGFloat) -> Bool {
                let names = nameBands(font: font), rest = titleBand + iconBand(square)
                return page.height - rest - names.top < square * 3 || page.width - rest - names.side < square * 5
            }
            while font > leastFont, isTight(slidingSquare(font: font)) { font = max(leastFont, font - 1) }
            var square = slidingSquare(font: font)
            while square > LabeledGridLayout.slidingSquare, isTight(square) { square -= 1 }
            // Until every title fits beside its section.
            while fittingTitle(side: square * CGFloat(items), lines: 2) == nil, square < largestSquare { square += 1 }
            let side = square * CGFloat(items)
            let lines = fittingTitle(side: side, lines: 1) == nil ? 2 : 1
            return LabeledGridLayout(labels: labels, square: square, fontSize: font, names: nameBands(font: font), iconBand: iconBand(square),
                                     title: title(lines: lines, size: fittingTitle(side: side, lines: lines) ?? 11),
                                     itemCount: items, columns: columns)
        }

        private var titleBand: CGFloat { title(lines: 1, size: titleSize).band }

        private func slidingSquare(font: CGFloat) -> CGFloat {
            max((LabeledGridLayout.slidingSquare * iconScale).rounded(), least(font: font) + 1)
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
        private func fittingTitle(side: CGFloat, lines: Int) -> CGFloat? {
            guard labels.contains(.titles) else { return titleSize }
            let names = (definition.rowCategories + definition.columnCategories).map { definition.categories[$0].name }
            return stride(from: titleSize, through: 11, by: -1).first { size in
                BoardTextFitting.minimalWidth(for: names, lines: lines, text: BoardFonts.measurer(size: size)) <= side - 4
            }
        }
    }
}
