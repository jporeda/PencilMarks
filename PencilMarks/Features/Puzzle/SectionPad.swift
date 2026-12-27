// The four arrows at the bottom right of the puzzle screen and of the whole
// grid. They move through the sections the way the staircase is laid out.

import SwiftUI

/// Four arrows in a cross. Each answers touches in a quarter of the whole
/// square, which is larger than the arrow looks.
struct SectionPad: View {
    let definition: GridDefinition
    /// The section the arrows go on from.
    let from: GridBlock
    /// The width and height of the cross.
    let side: CGFloat
    let onMove: (GridBlock) -> Void

    var body: some View {
        ZStack {
            PadCross().fill(PageColor.card).accessibilityHidden(true)
            ForEach(SectionDirection.allCases, id: \.self, content: arrow)
        }
        .frame(width: side, height: side)
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Other Sections")
    }

    private func arrow(_ direction: SectionDirection) -> some View {
        let next = definition.section(direction, of: from)
        let isUpright = direction == .up || direction == .down
        // From the middle of this half of the square to the middle of the cross's arm.
        let shift = side / 4 - side / 3
        return Button { if let next { onMove(next) } } label: {
            Image(systemName: direction.symbol)
                .font(.system(size: 18, weight: .bold))
                // A button that is off is drawn paler still.
                .foregroundStyle(next == nil ? PageColor.quietText : PageColor.link)
                .offset(x: direction == .left ? shift : direction == .right ? -shift : 0,
                        y: direction == .up ? shift : direction == .down ? -shift : 0)
                .frame(width: isUpright ? side : side / 2, height: isUpright ? side / 2 : side)
                .contentShape(Quarter(direction: direction))
        }
        .buttonStyle(.plain)
        .disabled(next == nil)
        .accessibilityLabel(direction.title)
        .accessibilityValue(next.map(definition.sectionName) ?? "")
        .frame(width: side, height: side, alignment: direction.edge)
    }
}

private extension SectionDirection {
    var title: String {
        switch self {
        case .up: "Section Above"
        case .down: "Section Below"
        case .left: "Section to the Left"
        case .right: "Section to the Right"
        }
    }

    var symbol: String {
        switch self {
        case .up: "chevron.up"
        case .down: "chevron.down"
        case .left: "chevron.left"
        case .right: "chevron.right"
        }
    }

    /// The side of the square this arrow's half is at.
    var edge: Alignment {
        switch self {
        case .up: .top
        case .down: .bottom
        case .left: .leading
        case .right: .trailing
        }
    }
}

/// The part of an arrow's half of the square that is its own: a triangle
/// from the square's edge to its middle.
private struct Quarter: Shape {
    let direction: SectionDirection

    func path(in rect: CGRect) -> Path {
        let topLeft = CGPoint(x: rect.minX, y: rect.minY), topRight = CGPoint(x: rect.maxX, y: rect.minY)
        let bottomLeft = CGPoint(x: rect.minX, y: rect.maxY), bottomRight = CGPoint(x: rect.maxX, y: rect.maxY)
        let points = switch direction {
        case .up: [topLeft, topRight, CGPoint(x: rect.midX, y: rect.maxY)]
        case .down: [bottomLeft, bottomRight, CGPoint(x: rect.midX, y: rect.minY)]
        case .left: [topLeft, bottomLeft, CGPoint(x: rect.maxX, y: rect.midY)]
        case .right: [topRight, bottomRight, CGPoint(x: rect.minX, y: rect.midY)]
        }
        var path = Path()
        path.addLines(points)
        path.closeSubpath()
        return path
    }
}

/// Two bars across each other, with rounded ends.
private struct PadCross: Shape {
    func path(in rect: CGRect) -> Path {
        let third = CGSize(width: rect.width / 3, height: rect.height / 3)
        let corner = CGSize(width: third.width / 4, height: third.width / 4)
        return Path(roundedRect: rect.insetBy(dx: third.width, dy: 0), cornerSize: corner)
            .union(Path(roundedRect: rect.insetBy(dx: 0, dy: third.height), cornerSize: corner))
    }
}
