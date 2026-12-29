// Draws squares, lines and marks into a SwiftUI Canvas.

import SwiftUI

/// Everything the squares show.
struct BoardPicture {
    var evaluation: GridEvaluation
    /// The square last tapped, which has a blue outline.
    var outlined: CellAddress?
    /// Squares drawn red because the person asked to be shown them.
    var flagged: Set<CellAddress>

    /// Whether a square is drawn red: asked for, or by the Show mistakes switch.
    func isWrong(_ square: CellAddress) -> Bool {
        flagged.contains(square) || evaluation.conflicts.contains(square)
    }
}

/// Draws the squares of a grid and what is in them.
enum BoardPainter {
    static let thinLine: CGFloat = 1
    static let thickLine: CGFloat = 2
    /// Up to this the lines are thinner, so that the marks stand out. From there they get thicker little by little.
    private static let smallSquare: CGFloat = 10
    private static let outlineLine: CGFloat = 2.5
    static let wrongWash = 0.18

    /// `visible` is the part of the squares that shows. Sections outside it are left out.
    static func draw(_ geometry: BoardGeometry, _ picture: BoardPicture, in context: inout GraphicsContext, visible: CGRect = .infinite) {
        let blocks = geometry.blocks.filter { geometry.frame(of: $0).map(visible.intersects) ?? false }
        for block in blocks {
            guard let frame = geometry.frame(of: block) else { continue }
            context.fill(Path(frame), with: .color(BoardColor.paper))
            eachSquare(of: block, geometry) { address, square in
                if picture.isWrong(address) { drawWrong(in: square, context: &context) }
                drawMark(picture.evaluation.mark(at: address), in: square, context: &context)
            }
            context.stroke(lines(in: frame, geometry), with: .color(BoardColor.line),
                           lineWidth: thinLine * min(1, max(0.5, 0.5 + (min(geometry.square.width, geometry.square.height) - smallSquare) / 4)))
        }
        for block in blocks {
            guard let frame = geometry.frame(of: block) else { continue }
            context.stroke(Path(frame), with: .color(.primary), lineWidth: thickLine)
        }
        if let outlined = picture.outlined, let hit = geometry.hit(for: outlined), let square = geometry.frame(of: hit) {
            context.stroke(Path(square), with: .color(BoardColor.blue), lineWidth: outlineLine)
        }
    }

    private static func eachSquare(of block: GridBlock, _ geometry: BoardGeometry,
                                   _ body: (CellAddress, CGRect) -> Void) {
        for row in 0..<geometry.itemCount {
            for column in 0..<geometry.itemCount {
                let hit = BoardHit(block: block, rowItem: row, columnItem: column)
                if let square = geometry.frame(of: hit) { body(hit.address, square) }
            }
        }
    }

    private static func lines(in frame: CGRect, _ geometry: BoardGeometry) -> Path {
        var path = Path()
        for index in 1..<max(2, geometry.itemCount) {
            let x = frame.minX + geometry.square.width * CGFloat(index)
            path.move(to: CGPoint(x: x, y: frame.minY))
            path.addLine(to: CGPoint(x: x, y: frame.maxY))
            let y = frame.minY + geometry.square.height * CGFloat(index)
            path.move(to: CGPoint(x: frame.minX, y: y))
            path.addLine(to: CGPoint(x: frame.maxX, y: y))
        }
        return path
    }

    /// A red wash, and a solid corner so it doesn't depend on color.
    private static func drawWrong(in square: CGRect, context: inout GraphicsContext) {
        context.fill(Path(square), with: .color(.red.opacity(wrongWash)))
        let side = min(square.width, square.height) * 0.36
        var corner = Path()
        corner.move(to: CGPoint(x: square.maxX - side, y: square.minY))
        corner.addLine(to: CGPoint(x: square.maxX, y: square.minY))
        corner.addLine(to: CGPoint(x: square.maxX, y: square.minY + side))
        corner.closeSubpath()
        context.fill(corner, with: .color(.red))
        context.stroke(Path(square.insetBy(dx: 1.5, dy: 1.5)), with: .color(.red), lineWidth: 1.5)
    }

    /// Draws a cross or a match, in the style for who made it.
    private static func drawMark(_ mark: EffectiveMark, in square: CGRect, context: inout GraphicsContext) {
        let style = BoardMarkStyle(isFromHelp: mark.isFromHelp, square: square.size)
        let ink = GraphicsContext.Shading.color(style.isMuted ? Color.secondary : Color.primary)
        let area = CGRect(x: square.midX - style.extent / 2, y: square.midY - style.extent / 2,
                          width: style.extent, height: style.extent)
        switch mark.mark {
        case .blank:
            break
        case .no:
            var cross = Path()
            cross.move(to: area.origin)
            cross.addLine(to: CGPoint(x: area.maxX, y: area.maxY))
            cross.move(to: CGPoint(x: area.maxX, y: area.minY))
            cross.addLine(to: CGPoint(x: area.minX, y: area.maxY))
            context.stroke(cross, with: ink, style: StrokeStyle(lineWidth: style.lineWidth, lineCap: .round))
        case .yes where style.isFilled:
            context.fill(Path(ellipseIn: area), with: ink)
        case .yes:
            context.stroke(Path(ellipseIn: area), with: ink, lineWidth: style.lineWidth)
        }
    }
}

/// The colors of the grid. The rest of the screen uses the same blue and
/// yellow, from `PageColor`.
enum BoardColor {
    static let paper = PageColor.card
    /// Between squares: strong enough to follow a row in light and dark mode.
    static let line = Color(UIColor { traits in
        traits.userInterfaceStyle == .dark ? UIColor(white: 1, alpha: 0.4) : UIColor(white: 0, alpha: 0.3)
    })
    static let blue = PageColor.link
    static let mentioned = PageColor.reading
}
