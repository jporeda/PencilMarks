// Draws the board's squares, rules and marks into a SwiftUI Canvas.

import SwiftUI

/// Draws a board: the paper, mistake flags, thin rules between squares,
/// thick rules between blocks, and every mark.
enum BoardPainter {
    static let thinRule: CGFloat = 0.5
    static let thickRule: CGFloat = 2

    /// Draws the whole board for a geometry and what the grid shows.
    static func draw(_ geometry: BoardGeometry, evaluation: GridEvaluation, in context: inout GraphicsContext) {
        let paper = GraphicsContext.Shading.color(Color(uiColor: .systemBackground))
        let thin = GraphicsContext.Shading.color(Color.primary.opacity(0.3))
        let thick = GraphicsContext.Shading.color(Color.primary)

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
        drawNameRules(geometry, thin: thin, thick: thick, context: &context)
        for block in geometry.blocks {
            guard let frame = geometry.frame(of: block) else { continue }
            context.stroke(Path(frame), with: thick, lineWidth: thickRule)
        }
    }

    /// Rules through the names: thin between item names, thick where one
    /// category's names end and the next begin.
    private static func drawNameRules(_ geometry: BoardGeometry, thin: GraphicsContext.Shading,
                                      thick: GraphicsContext.Shading, context: inout GraphicsContext) {
        let origin = geometry.gridOrigin
        let size = geometry.contentSize
        var thinPath = Path()
        var thickPath = Path()
        for label in geometry.sideLabels {
            thinPath.move(to: CGPoint(x: label.frame.minX, y: label.frame.minY))
            thinPath.addLine(to: CGPoint(x: origin.x, y: label.frame.minY))
        }
        for label in geometry.topLabels {
            thinPath.move(to: CGPoint(x: label.frame.minX, y: label.frame.minY))
            thinPath.addLine(to: CGPoint(x: label.frame.minX, y: origin.y))
        }
        for index in 0...geometry.rowCategories.count {
            let y = origin.y + geometry.blockSide * CGFloat(index)
            thickPath.move(to: CGPoint(x: 0, y: y))
            thickPath.addLine(to: CGPoint(x: origin.x, y: y))
        }
        for index in 0...geometry.columnCategories.count {
            let x = origin.x + geometry.blockSide * CGFloat(index)
            thickPath.move(to: CGPoint(x: x, y: 0))
            thickPath.addLine(to: CGPoint(x: x, y: origin.y))
        }
        if geometry.sideHeaderWidth > 0 {
            thinPath.move(to: CGPoint(x: geometry.sideHeaderWidth, y: origin.y))
            thinPath.addLine(to: CGPoint(x: geometry.sideHeaderWidth, y: size.height))
        }
        if geometry.topHeaderHeight > 0 {
            thinPath.move(to: CGPoint(x: origin.x, y: geometry.topHeaderHeight))
            thinPath.addLine(to: CGPoint(x: size.width, y: geometry.topHeaderHeight))
        }
        context.stroke(thinPath, with: thin, lineWidth: thinRule)
        context.stroke(thickPath, with: thick, lineWidth: thickRule)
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
