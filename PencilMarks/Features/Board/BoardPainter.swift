// Draws the board's squares, rules and marks, and the rules through its
// names, into SwiftUI Canvases.

import SwiftUI

/// The part of a board's names that one layer shows. Each part is held
/// in place separately while the squares scroll.
enum BoardNamePart: Sendable {
    /// The names (and their category band) down the left.
    case side
    /// The names (and their category band) across the top.
    case top
    /// The empty corner above the side names and left of the top names.
    case corner
}

/// Draws a board: the paper, mistake flags, thin rules between squares,
/// thick rules between blocks, every mark, and the rules through the names.
enum BoardPainter {
    static let thinRule: CGFloat = 1
    static let thickRule: CGFloat = 2

    /// The paper the squares are drawn on.
    static let paperColor = UIColor.systemBackground
    /// The thin rules between squares and between names: strong enough to
    /// follow a row across the grid in light and in dark mode.
    static let thinRuleColor = UIColor { traits in
        traits.userInterfaceStyle == .dark ? UIColor(white: 1, alpha: 0.5) : UIColor(white: 0, alpha: 0.45)
    }
    /// The thick rules around blocks and between categories.
    static let thickRuleColor = UIColor.label

    /// Draws the squares of a board and what the grid shows in them.
    static func draw(_ geometry: BoardGeometry, evaluation: GridEvaluation, in context: inout GraphicsContext) {
        let paper = GraphicsContext.Shading.color(Color(uiColor: paperColor))
        let thin = GraphicsContext.Shading.color(Color(uiColor: thinRuleColor))
        let thick = GraphicsContext.Shading.color(Color(uiColor: thickRuleColor))

        for block in geometry.blocks {
            guard let frame = geometry.frame(of: block) else { continue }
            context.fill(Path(frame), with: paper)
            for row in 0..<geometry.itemCount {
                for column in 0..<geometry.itemCount {
                    let hit = BoardHit(block: block, rowItem: row, columnItem: column)
                    let isConflict = evaluation.conflicts.contains(hit.address)
                    let mark = evaluation.mark(at: hit.address)
                    guard isConflict || mark.mark != .blank, let square = geometry.frame(of: hit) else { continue }
                    if isConflict { drawMistake(in: square, context: &context) }
                    drawMark(mark, in: square, context: &context)
                }
            }
            var lines = Path()
            for index in 1..<max(1, geometry.itemCount) {
                let offset = geometry.cell * CGFloat(index)
                lines.move(to: CGPoint(x: frame.minX + offset, y: frame.minY))
                lines.addLine(to: CGPoint(x: frame.minX + offset, y: frame.maxY))
                lines.move(to: CGPoint(x: frame.minX, y: frame.minY + offset))
                lines.addLine(to: CGPoint(x: frame.maxX, y: frame.minY + offset))
            }
            context.stroke(lines, with: thin, lineWidth: thinRule)
        }
        for block in geometry.blocks {
            guard let frame = geometry.frame(of: block) else { continue }
            context.stroke(Path(frame), with: thick, lineWidth: thickRule)
        }
    }

    /// Draws the rules through one part of the names: thin between item
    /// names, thick where one category's names end and the next begin,
    /// and thick along the edge where the names meet the squares.
    static func drawNameRules(_ geometry: BoardGeometry, part: BoardNamePart, in context: inout GraphicsContext) {
        let origin = geometry.gridOrigin
        let size = geometry.contentSize
        var thinPath = Path()
        var thickPath = Path()
        func line(_ path: inout Path, from start: CGPoint, to end: CGPoint) {
            path.move(to: start)
            path.addLine(to: end)
        }
        switch part {
        case .side:
            for label in geometry.sideLabels {
                line(&thinPath, from: CGPoint(x: label.frame.minX, y: label.frame.minY),
                     to: CGPoint(x: origin.x, y: label.frame.minY))
            }
            for index in 1...max(1, geometry.rowCategories.count) {
                let y = origin.y + geometry.blockSide * CGFloat(index)
                line(&thickPath, from: CGPoint(x: 0, y: y), to: CGPoint(x: origin.x, y: y))
            }
            if geometry.sideHeaderWidth > 0 {
                line(&thinPath, from: CGPoint(x: geometry.sideHeaderWidth, y: origin.y),
                     to: CGPoint(x: geometry.sideHeaderWidth, y: size.height))
            }
            line(&thickPath, from: CGPoint(x: origin.x, y: origin.y), to: CGPoint(x: origin.x, y: size.height))
        case .top:
            for label in geometry.topLabels {
                line(&thinPath, from: CGPoint(x: label.frame.minX, y: label.frame.minY),
                     to: CGPoint(x: label.frame.minX, y: origin.y))
            }
            for index in 1...max(1, geometry.columnCategories.count) {
                let x = origin.x + geometry.blockSide * CGFloat(index)
                line(&thickPath, from: CGPoint(x: x, y: 0), to: CGPoint(x: x, y: origin.y))
            }
            if geometry.topHeaderHeight > 0 {
                line(&thinPath, from: CGPoint(x: origin.x, y: geometry.topHeaderHeight),
                     to: CGPoint(x: size.width, y: geometry.topHeaderHeight))
            }
            line(&thickPath, from: CGPoint(x: origin.x, y: origin.y), to: CGPoint(x: size.width, y: origin.y))
        case .corner:
            line(&thickPath, from: CGPoint(x: 0, y: origin.y), to: CGPoint(x: origin.x, y: origin.y))
            line(&thickPath, from: CGPoint(x: origin.x, y: 0), to: CGPoint(x: origin.x, y: origin.y))
        }
        context.stroke(thinPath, with: .color(Color(uiColor: thinRuleColor)), lineWidth: thinRule)
        context.stroke(thickPath, with: .color(Color(uiColor: thickRuleColor)),
                       style: StrokeStyle(lineWidth: thickRule, lineCap: .square))
    }

    /// Flags a square as a mistake: a red wash, and a solid corner so the
    /// flag does not depend on colour.
    private static func drawMistake(in square: CGRect, context: inout GraphicsContext) {
        context.fill(Path(square), with: .color(Color.red.opacity(0.22)))
        let side = square.width * 0.38
        var corner = Path()
        corner.move(to: CGPoint(x: square.maxX - side, y: square.minY))
        corner.addLine(to: CGPoint(x: square.maxX, y: square.minY))
        corner.addLine(to: CGPoint(x: square.maxX, y: square.minY + side))
        corner.closeSubpath()
        context.fill(corner, with: .color(.red))
        context.stroke(Path(square.insetBy(dx: 1.5, dy: 1.5)), with: .color(.red), lineWidth: 1.5)
    }

    /// Draws a cross or a dot in a square, in the style for who made it.
    private static func drawMark(_ mark: EffectiveMark, in square: CGRect, context: inout GraphicsContext) {
        guard mark.mark != .blank else { return }
        let style = BoardMarkStyle(isFromHelp: mark.isFromHelp, cell: square.width)
        let ink = GraphicsContext.Shading.color(style.isMuted ? Color.secondary : Color.primary)
        let inset = (square.width - style.extent) / 2
        let area = square.insetBy(dx: inset, dy: inset)
        switch mark.mark {
        case .blank:
            break
        case .no:
            var cross = Path()
            cross.move(to: CGPoint(x: area.minX, y: area.minY))
            cross.addLine(to: CGPoint(x: area.maxX, y: area.maxY))
            cross.move(to: CGPoint(x: area.maxX, y: area.minY))
            cross.addLine(to: CGPoint(x: area.minX, y: area.maxY))
            context.stroke(cross, with: ink, style: StrokeStyle(lineWidth: style.lineWidth, lineCap: .round))
        case .yes:
            let dot = Path(ellipseIn: area)
            if style.isFilled {
                context.fill(dot, with: ink)
            } else {
                context.stroke(dot, with: ink, lineWidth: style.lineWidth)
            }
        }
    }
}
