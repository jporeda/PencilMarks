// The four arrows to the other sections: one by one among the buttons of the
// puzzle screen, and as a cross at the largest text sizes. They move through the
// sections the way the staircase is laid out.

import SwiftUI

/// One arrow, a button of the same size as those beside it.
struct SectionArrow: View {
    let direction: SectionDirection
    let definition: GridDefinition
    /// The section the arrow goes on from.
    let from: GridBlock
    let onMove: (GridBlock) -> Void
    @Environment(\.areControlsOff) private var isOff

    var body: some View {
        let next = definition.section(direction, of: from)
        Button { if let next { onMove(next) } } label: {
            Image(systemName: direction.symbol)
                .font(.system(size: 20, weight: .bold))
                // An arrow that is off is still a button, so its place doesn't look empty.
                .foregroundStyle(next == nil ? PageColor.quietText : isOff ? PageColor.off : PageColor.link)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .controlBackground(PageColor.card, isLarge: false)
        }
        .leads(direction, to: next, in: definition)
    }
}

/// Four arrows in a cross. Each answers touches in a quarter of the whole
/// box, which is larger than the arrow looks.
struct SectionPad: View {
    let definition: GridDefinition
    /// The section the arrows go on from.
    let from: GridBlock
    let size: CGSize
    let onMove: (GridBlock) -> Void

    var body: some View {
        ZStack {
            // Paler between the arms, so that no gap is beside the grid.
            RoundedRectangle(cornerRadius: Corner.arrows).fill(BoardColor.betweenArrows).accessibilityHidden(true)
            PadCross().fill(PageColor.card).accessibilityHidden(true)
            ForEach(SectionDirection.allCases, id: \.self, content: arrow)
        }
        .frame(width: size.width, height: size.height)
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Other Sections")
    }

    private func arrow(_ direction: SectionDirection) -> some View {
        let next = definition.section(direction, of: from)
        let isUpright = direction == .up || direction == .down
        // From the middle of this half of the box to the middle of the cross's arm.
        let across = size.width / 4 - size.width / 3, along = size.height / 4 - size.height / 3
        return Button { if let next { onMove(next) } } label: {
            Image(systemName: direction.symbol)
                .font(.system(size: 18, weight: .bold))
                // A button that is off is drawn paler still.
                .foregroundStyle(next == nil ? PageColor.quietText : PageColor.link)
                .offset(x: direction == .left ? across : direction == .right ? -across : 0,
                        y: direction == .up ? along : direction == .down ? -along : 0)
                .frame(width: isUpright ? size.width : size.width / 2, height: isUpright ? size.height / 2 : size.height)
                .contentShape(Quarter(direction: direction))
        }
        .leads(direction, to: next, in: definition)
        .frame(width: size.width, height: size.height, alignment: direction.edge)
    }
}

private extension View {
    /// What every arrow's button says, and that it is off where there is no section.
    func leads(_ direction: SectionDirection, to next: GridBlock?, in definition: GridDefinition) -> some View {
        buttonStyle(.plain)
            .disabled(next == nil)
            .accessibilityLabel(direction.title)
            .accessibilityValue(next.map(definition.sectionName) ?? "")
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
        let round = min(third.width, third.height) / 4, corner = CGSize(width: round, height: round)
        return Path(roundedRect: rect.insetBy(dx: third.width, dy: 0), cornerSize: corner)
            .union(Path(roundedRect: rect.insetBy(dx: 0, dy: third.height), cornerSize: corner))
    }
}
