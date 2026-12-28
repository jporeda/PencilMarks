// The sizes of the whole grid: whether it fits its room or slides, and
// where its titles are. Pure maths.

import CoreGraphics

/// What the whole grid shows beside its squares. The category names always show.
enum WholeGridLabels: String, CaseIterable {
    case none, names, icons

    /// Where the choice is remembered, for every puzzle.
    static let key = "wholeGridLabels"
    /// The same for one section: whether it shows icons in place of names.
    static let sectionKey = "sectionShowsIcons"
    /// Where it is remembered whether one section shows its categories' names.
    static let titlesKey = "sectionShowsTitles"

    /// All three in the order they are offered, with the least beside the grid first.
    static let round: [WholeGridLabels] = [.none, .icons, .names]

    /// What tapping one of the three leaves on: that one, or the next when it was on already.
    func choosing(_ choice: WholeGridLabels) -> WholeGridLabels { self == choice ? next : choice }

    /// The next of the three, and after names titles only again.
    var next: WholeGridLabels {
        switch self {
        case .none: .icons
        case .icons: .names
        case .names: .none
        }
    }

    /// What shows, on its button.
    var word: String {
        switch self {
        case .none: "Titles"
        case .icons: "Icons"
        case .names: "Names"
        }
    }

    /// What shows, for VoiceOver.
    var spoken: String {
        switch self {
        case .none: "Titles only"
        case .icons: "Titles and icons"
        case .names: "Titles and names"
        }
    }

    /// What tapping a button leaves on: the other one goes off, and the one that is on goes off.
    func tapping(_ button: WholeGridLabels) -> WholeGridLabels { self == button ? .none : button }
}

/// The room for names or icons down the side and across the top.
struct Bands: Equatable {
    var side: CGFloat
    var top: CGFloat
}

/// Squares, titles and the names or icons if any, all at one size at both edges.
struct LabeledGridLayout: Equatable {
    /// The width of one square.
    var square: CGFloat
    /// The height of one square: as much as fills the page, however wide it is.
    private(set) var row: CGFloat = 0
    /// The size of the names; 0 without names.
    var fontSize: CGFloat
    /// The room for the names or icons, which is their length; 0 without either.
    var band: Bands
    /// How many lines a name at the side can take.
    private(set) var sideLines = 1
    var titleSize: CGFloat
    var titleLines: Int
    /// The room for the category names.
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
    /// The part of the page a name may take when the grid slides.
    private static let largestBand: CGFloat = 0.45

    /// The size of one section.
    var part: CGSize { CGSize(width: square * CGFloat(itemCount), height: row * CGFloat(itemCount)) }
    /// The room at the left of the squares.
    var left: CGFloat { titleBand + band.side }
    /// The room above the squares.
    var head: CGFloat { titleBand + band.top }
    /// The size of all the squares.
    var squares: CGSize { CGSize(width: part.width * CGFloat(columns), height: part.height * CGFloat(columns)) }
    /// The height of everything with squares as high as they are wide.
    var leastHeight: CGFloat { head + square * CGFloat(itemCount * columns) }
    var tile: CGFloat { min(Self.usualTile, square - 1) }

    init(definition: GridDefinition, labels: WholeGridLabels, page: CGSize, textScale: CGFloat) {
        let sizes = Sizes(definition: definition, labels: labels, textScale: textScale)
        self = sizes.fitting(page) ?? sizes.sliding(in: page)
        // Squares fill the page: all of them, or as many whole ones as are in view of a grid that slides.
        let count = itemCount * columns
        func filling(_ length: CGFloat) -> CGFloat {
            Self.down(length / CGFloat(min(count, max(1, Int(length / square + 0.001)))))
        }
        row = max(1, filling(page.height - head))
        if left + squares.width > page.width + 0.5 { square = max(square, filling(page.width - left)) }
    }

    /// The same grid with every section in view, however small its squares, and only titles beside it.
    static func everySection(of definition: GridDefinition, page: CGSize) -> LabeledGridLayout {
        Sizes(definition: definition, labels: .none, textScale: 1).everySection(in: page)
    }

    /// Rounded down to a pixel of the sharpest screens.
    private static func down(_ length: CGFloat) -> CGFloat { (length * 3).rounded(.down) / 3 }

    private init(square: CGFloat, fontSize: CGFloat, band: Bands, title: (size: CGFloat, lines: Int, band: CGFloat),
                 itemCount: Int, columns: Int) {
        self.square = square
        self.fontSize = fontSize
        self.band = band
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
        func fitting(_ page: CGSize) -> LabeledGridLayout? {
            let width = page.width
            func layout(font: CGFloat, sideLines: Int = 1) -> LabeledGridLayout? {
                for lines in 1...2 {
                    var layout = LabeledGridLayout(square: 0, fontSize: font, band: bands(font: font, square: largestSquare),
                                                   title: title(lines: lines, size: titleSize), itemCount: items,
                                                   columns: columns)
                    if sideLines > 1 {
                        layout.sideLines = sideLines
                        layout.band.side = wrappedBand(font: font, lines: sideLines)
                        let row = (page.height - layout.head) / CGFloat(items * columns)
                        guard row >= BoardFonts.measurer(size: font).lineHeight * CGFloat(sideLines) else { return nil }
                    }
                    layout.square = square(width, layout)
                    if labels == .icons { layout.band = bands(font: 0, square: layout.square) }
                    guard layout.square >= least(font: font) else { return nil }
                    if let title = fittingTitle(side: layout.part.width, lines: lines) {
                        (layout.titleSize, layout.titleLines) = (title, lines)
                        return layout
                    }
                }
                return nil
            }
            if labels != .names { return layout(font: 0) }
            let fonts = [usualFont, 12, leastFont].map { min(BoardFonts.largest, $0 * textScale) }
            let plain = fonts.lazy.compactMap { layout(font: $0) }.first
            // Long names at the side take two lines where that makes the squares clearly wider.
            let wrapped = fonts.lazy.compactMap { layout(font: $0, sideLines: 2) }.first
            guard let wrapped, wrapped.square > (plain?.square ?? 0) * 1.1 else { return plain }
            return wrapped
        }

        /// Every section in the page.
        func everySection(in page: CGSize) -> LabeledGridLayout {
            let names = definition.categories.map(\.name)
            // The room beside a title of two lines, the most it can take.
            let most = title(lines: 2, size: titleSize).band
            let title = LabeledGridLayout.fitting(names, width: (page.width - most) / CGFloat(columns) - 4)
            var layout = LabeledGridLayout(square: 0, fontSize: 0, band: Bands(side: 0, top: 0),
                                           title: self.title(lines: title.lines, size: title.size), itemCount: items, columns: columns)
            layout.square = max(1, (page.width - layout.left) / CGFloat(items * columns))
            layout.row = max(1, (page.height - layout.head) / CGFloat(items * columns))
            return layout
        }

        /// Comfortable sizes, for a grid that is larger than the page.
        func sliding(in page: CGSize) -> LabeledGridLayout {
            var font: CGFloat = labels == .names ? min(BoardFonts.largest, usualFont * textScale) : 0
            let most = min(page.width, page.height) * largestBand
            while font > usualFont, longest(bands(font: font, square: 0)) > most { font = max(usualFont, font - 1) }
            // Smaller still, rather than names with hardly any squares.
            func isTight(_ square: CGFloat) -> Bool {
                let bands = bands(font: font, square: square)
                return page.height - titleBand - bands.top < square * 3 || page.width - titleBand - bands.side < square * 5
            }
            while font > leastFont, isTight(slidingSquare(font: font)) { font = max(leastFont, font - 1) }
            var square = slidingSquare(font: font)
            while square > LabeledGridLayout.slidingSquare, isTight(square) { square -= 1 }
            // Until every title fits beside its section.
            while fittingTitle(side: square * CGFloat(items), lines: 2) == nil, square < largestSquare { square += 1 }
            let side = square * CGFloat(items)
            let lines = fittingTitle(side: side, lines: 1) == nil ? 2 : 1
            return LabeledGridLayout(square: square, fontSize: font, band: bands(font: font, square: square),
                                     title: title(lines: lines, size: fittingTitle(side: side, lines: lines) ?? 11),
                                     itemCount: items, columns: columns)
        }

        private var titleBand: CGFloat { title(lines: 1, size: titleSize).band }

        private func slidingSquare(font: CGFloat) -> CGFloat {
            max((LabeledGridLayout.slidingSquare * iconScale).rounded(), least(font: font) + 1)
        }

        private func square(_ width: CGFloat, _ layout: LabeledGridLayout) -> CGFloat {
            let count = CGFloat(items * columns)
            var square = min(largestSquare, down((width - layout.left) / count))
            guard labels == .icons else { return square }
            // Smaller squares have smaller icons, which leave more room.
            let step: CGFloat = 1 / 3
            while square + step <= largestSquare,
                  (square + step) * count + layout.titleBand + bands(font: 0, square: square + step).side <= width { square += step }
            return square
        }

        private func least(font: CGFloat) -> CGFloat {
            switch labels {
            case .none: leastSquare
            case .icons: leastSquare * iconScale
            case .names: max(leastSquare, BoardFonts.measurer(size: font).lineHeight)
            }
        }

        private func longest(_ bands: Bands) -> CGFloat { max(bands.side, bands.top) }

        private func bands(font: CGFloat, square: CGFloat) -> Bands {
            Bands(side: band(definition.rowCategories, font: font, square: square),
                  top: band(definition.columnCategories, font: font, square: square))
        }

        private func band(_ categories: [Int], font: CGFloat, square: CGFloat) -> CGFloat {
            if labels == .none { return 0 }
            if labels == .icons { return min(usualTile, square - 1) + 6 }
            let text = BoardFonts.measurer(size: font)
            // A name of over 20 characters may be drawn a little smaller.
            let widths = categories.flatMap { definition.categories[$0].items }
                .map { BoardTextFitting.singleLineWidth(of: $0, text: text) * ($0.count > 20 ? 0.6 : 1) }
            return (widths.max() ?? 0).rounded(.up) + 8
        }

        /// The room at the side for names of up to so many lines, with no word broken.
        private func wrappedBand(font: CGFloat, lines: Int) -> CGFloat {
            let names = definition.rowCategories.flatMap { definition.categories[$0].items }
            return BoardTextFitting.minimalWidth(for: names, lines: lines, text: BoardFonts.measurer(size: font)) + 8
        }

        private var titleSize: CGFloat { min(BoardFonts.largest, usualFont * textScale) }

        private func title(lines: Int, size: CGFloat) -> (size: CGFloat, lines: Int, band: CGFloat) {
            (size, lines, BoardFonts.measurer(size: titleSize).lineHeight * CGFloat(lines) + 2)
        }

        /// The largest size at which every title fits a section's side without breaking a word.
        private func fittingTitle(side: CGFloat, lines: Int) -> CGFloat? {
            let names = (definition.rowCategories + definition.columnCategories).map { definition.categories[$0].name }
            return stride(from: titleSize, through: 11, by: -1).first { size in
                BoardTextFitting.minimalWidth(for: names, lines: lines, text: BoardFonts.measurer(size: size)) <= side - 4
            }
        }
    }
}
