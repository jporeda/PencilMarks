// How the names beside the squares lean, so that they are easier to read and take less room. Pure maths.

import CoreGraphics
import Synchronization
import UIKit

/// The angles a person chose for the names on both edges, in degrees. Nil is the best the app knows.
struct NameAngles: Equatable, Hashable {
    /// From upright, for the names over the columns.
    var top: CGFloat?
    /// From level, for the names beside the rows.
    var side: CGFloat?

    static let best = NameAngles()

    /// Where each is remembered for every puzzle. Nothing is there until a person chooses, so that who never does
    /// gets what later versions find best.
    static let topKey = "nameAngleTop"
    static let sideKey = "nameAngleSide"

    subscript(edge: NameLean.Edge) -> CGFloat? {
        get { edge == .top ? top : side }
        set { if edge == .top { top = newValue } else { side = newValue } }
    }
}

/// Names of one edge that lean, all by one angle. They read towards the squares: over the columns downwards
/// and to the right, and beside the rows to the right and downwards. Each ends in the middle of its own column
/// or row. Its strip, which is what takes taps and is tinted, is its column or row carried on along the lean,
/// so the strips lie side by side without a gap and none is over another.
///
/// The two edges are each other's mirror image. What is said here of columns and of a band's height is true of
/// rows and the band's width at the side.
struct NameLean: Equatable {
    enum Edge { case top, side }

    /// The angle over the columns, from upright, where there is room for it. Less is harder to read and
    /// makes the band higher. With more, neighbors touch and the first names reach past the screen.
    static let bestAtTop: CGFloat = 30
    /// The angle beside the rows, from level, where there is room for it. More takes less width.
    static let bestAtSide: CGFloat = 45
    /// How much farther apart two names of several lines are than the lines of one, so that it is plain which belong together.
    static let between: CGFloat = 4

    /// What there is to lean, measured upright.
    struct Names {
        /// The longest line of a name, and the most lines one takes in its column.
        var longest: CGFloat
        var lines = 1
        var font: Font
        /// The width of a column.
        var square: CGFloat
        /// The height of the names' band when they are upright, and the clear space in it at both ends of the longest together.
        var height: CGFloat
        var padding: CGFloat
        /// How much farther apart two names are than the lines of one, where that matters.
        var between: CGFloat?
    }

    /// The heights of a font, measured from the middle of a line of it.
    struct Font {
        /// From one line of a name to the next: closer than usual, so that it is plain which lines belong together.
        var line: CGFloat
        /// How far capitals reach over the middle, and tails under it.
        var above: CGFloat
        var below: CGFloat
    }

    let edge: Edge
    var degrees: CGFloat
    /// The height of the names' band.
    var height: CGFloat
    /// The room for a line of a name along the lean.
    let length: CGFloat
    /// How far over the band's bottom the middle of a line's end is.
    let end: CGFloat
    /// How far a line is moved up its letters, so that those and not the line are in the middle of the strip.
    let lift: CGFloat
    /// From one line of a name to the next.
    let line: CGFloat

    private var radians: CGFloat { degrees * .pi / 180 }
    /// How far a strip moves to the left for each point it is higher.
    var slope: CGFloat { tan(radians) }
    /// How far the strips reach past the first column at the top.
    var overhang: CGFloat { slope * height }
    /// How far a level name is turned, clockwise and in degrees.
    var turn: CGFloat { edge == .top ? 90 - degrees : degrees }

    /// The clear space at a name's two ends together: the least, and what there is where the band can be that high.
    private static let leastGaps: CGFloat = 1.5
    private static let gaps: CGFloat = 3
    /// The angle goes down by this much until there is room.
    private static let step: CGFloat = 0.5

    /// The angle wished for, or the largest there is room for. The band is never higher than upright
    /// names need, so the squares lose nothing, and as low as the angle allows. `mayGrow` lets it be higher,
    /// for an angle a person asked for. `fits` says whether the
    /// strips can reach so far past the first column with a band so high.
    init(_ wish: CGFloat, edge: Edge = .top, names: Names, leastHeight: CGFloat = 0, mayGrow: Bool = false,
         fits: (_ overhang: CGFloat, _ height: CGFloat) -> Bool) {
        self.edge = edge

        var found: (degrees: CGFloat, height: CGFloat) = (0, names.height)
        for degrees in stride(from: wish, to: 0, by: -Self.step) {
            let radians = degrees * .pi / 180, needed = Self.height(of: names, radians)
            guard mayGrow || needed + Self.leastGaps <= names.height, Self.isClear(names, radians) else { continue }
            let wanted = max(needed + Self.gaps, names.longest * cos(radians) + names.padding).rounded(.up)
            let height = min(mayGrow ? .infinity : names.height, max(leastHeight, wanted))
            guard fits(tan(radians) * height, height) else { continue }
            found = (degrees, height)
            break
        }
        (degrees, height) = found
        let radians = degrees * .pi / 180
        // What is over goes to both ends, a little more to the one at the squares.
        let spare = max(0, height - Self.height(of: names, radians))
        line = names.font.line
        lift = (names.font.below - names.font.above) / 2
        // The tails of leaning letters are nearest to the squares below, and capitals to those beside.
        let (near, far) = edge == .top ? (names.font.below, names.font.above) : (names.font.above, names.font.below)
        end = min(3, spare * 0.6) + near * sin(radians)
        length = max(0, (height - end - far * sin(radians) - min(0.5, spare * 0.4)) / cos(radians))
    }

    /// How high the longest line is at an angle, with the corners of its letters. Each line ends at the squares, so more lines are no higher.
    private static func height(of names: Names, _ radians: CGFloat) -> CGFloat {
        names.longest * cos(radians) + (names.font.above + names.font.below) * sin(radians)
    }

    /// Whether names beside each other don't touch. Leaning brings them closer.
    private static func isClear(_ names: Names, _ radians: CGFloat) -> Bool {
        let letters = names.font.above + names.font.below + names.font.line * CGFloat(names.lines - 1)
        let apart = names.lines > 1 ? names.between.map { names.font.line * CGFloat(names.lines) + $0 } : nil
        return max(letters + 1, apart ?? 0) <= names.square * cos(radians)
    }

    // MARK: Places

    /// The middle of one of a name's lines from the middle of its column or row at the squares. All lines
    /// end at the squares. Over the columns the first is at the right, and beside the rows on top.
    func middle(ofLine index: Int = 0, of lines: Int = 1) -> CGPoint {
        let up = end + length / 2 * cos(radians)
        let aside = ((CGFloat(lines - 1) / 2 - CGFloat(index)) * line + lift) / cos(radians)
        return edge == .top ? CGPoint(x: aside - up * slope, y: -up) : CGPoint(x: -up, y: -aside - up * slope)
    }

    /// The strip of a column or row whose place in the band is given.
    func strip(over place: CGRect) -> CGPath { Self.strip(over: place, edge: edge, slope: slope) }

    static func strip(over place: CGRect, edge: Edge, slope: CGFloat) -> CGPath {
        let path = CGMutablePath(), across = edge == .top ? -place.height * slope : 0, down = edge == .top ? 0 : -place.width * slope
        // The two corners at the squares, and the two at the names' beginning.
        let near = edge == .top ? [CGPoint(x: place.maxX, y: place.maxY), CGPoint(x: place.minX, y: place.maxY)]
            : [CGPoint(x: place.maxX, y: place.maxY), CGPoint(x: place.maxX, y: place.minY)]
        let far = edge == .top ? [CGPoint(x: place.minX, y: place.minY), CGPoint(x: place.maxX, y: place.minY)]
            : [CGPoint(x: place.minX, y: place.minY), CGPoint(x: place.minX, y: place.maxY)]
        path.addLines(between: near + far.map { CGPoint(x: $0.x + across, y: $0.y + down) })
        path.closeSubpath()
        return path
    }
}

extension BoardFonts {
    /// The heights of the names' letters at a size.
    static func lean(size: CGFloat) -> NameLean.Font {
        leans.withLock { known in
            if let font = known[size] { return font }
            let font = measuredLean(size: size)
            known[size] = font
            return font
        }
    }

    /// Choosing an angle asks for the same few sizes many times.
    private static let leans = Mutex<[CGFloat: NameLean.Font]>([:])

    private static func measuredLean(size: CGFloat) -> NameLean.Font {
        let font = UIFont.systemFont(ofSize: size, weight: .bold)
        let middle = (font.ascender + font.descender) / 2
        return .init(line: size * 1.1, above: font.capHeight - middle, below: middle - font.descender)
    }
}
