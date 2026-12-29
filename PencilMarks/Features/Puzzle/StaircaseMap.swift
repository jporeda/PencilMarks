// A small picture of the grid's sections, and the map made of it that fills
// the empty corner of a whole grid that slides.

import SwiftUI

/// Where each section is in a picture of the staircase. Pure maths.
struct StaircaseBoxes {
    let definition: GridDefinition
    /// The size of one section's box.
    let box: CGSize

    /// Boxes that fill a size.
    init(definition: GridDefinition, filling size: CGSize) {
        self.definition = definition
        let count = CGFloat(max(1, definition.columnCategories.count))
        box = CGSize(width: size.width / count, height: size.height / count)
    }

    /// Square boxes, for a small picture.
    init(definition: GridDefinition, squaresIn size: CGSize) {
        self.definition = definition
        let side = min(size.width, size.height) / CGFloat(max(3, definition.columnCategories.count))
        box = CGSize(width: side, height: side)
    }

    func frame(of section: GridBlock) -> CGRect? {
        guard let row = definition.rowCategories.firstIndex(of: section.rowCategory),
              let column = definition.columnCategories.firstIndex(of: section.columnCategory) else { return nil }
        return CGRect(x: box.width * CGFloat(column), y: box.height * CGFloat(row), width: box.width, height: box.height)
    }

    /// The section at a point, or nil in the picture's own empty corner.
    func section(at point: CGPoint) -> GridBlock? {
        definition.blocks.first { frame(of: $0)?.contains(point) == true }
    }
}

/// The grid's sections as small boxes: the open one, if it is given, filled in, those with a
/// name of the clue being read outlined in orange, and those where its names
/// cross in pink, which are also tinted so that it doesn't depend on the color.
struct StaircasePicture: View {
    let definition: GridDefinition
    let open: GridBlock?
    let highlighted: Set<GridBlock>
    let crossing: Set<GridBlock>
    /// Boxes as wide and high as there is room for, rather than square ones.
    var fills = false

    var body: some View {
        Canvas { context, size in
            let boxes = fills ? StaircaseBoxes(definition: definition, filling: size)
                : StaircaseBoxes(definition: definition, squaresIn: size)
            for section in definition.blocks {
                guard let frame = boxes.frame(of: section) else { continue }
                let box = Path(roundedRect: frame.insetBy(dx: 2, dy: 2), cornerRadius: min(frame.width, frame.height) / 6)
                if section == open {
                    context.fill(box, with: .color(PageColor.link))
                    if crossing.contains(section) {
                        // A pink middle in the blue, since an edge is lost against it.
                        let middle = frame.insetBy(dx: frame.width * 0.22, dy: frame.height * 0.22)
                        context.fill(Path(roundedRect: middle, cornerRadius: min(middle.width, middle.height) / 4), with: .color(PageColor.crossing))
                    }
                } else if crossing.contains(section) {
                    context.fill(box, with: .color(PageColor.crossing.opacity(0.35)))
                    context.stroke(box, with: .color(PageColor.crossing), lineWidth: 3)
                } else if highlighted.contains(section) {
                    context.stroke(box, with: .color(PageColor.readingEdge), lineWidth: 3)
                } else {
                    context.stroke(box, with: .color(PageColor.quietText.opacity(0.6)), lineWidth: 1)
                }
            }
        }
        .accessibilityHidden(true)
    }
}

/// The map in the empty corner of a sliding grid, in the part of it most in
/// view: tapping a section there goes to it.
struct StaircaseCornerMap: View {
    let session: GridPuzzleSession
    let layout: LabeledGridLayout
    /// How much of the squares shows, and how far they have slid.
    let view: CGSize
    let scroll: BoardScrollState
    let onChoose: (GridBlock) -> Void
    @Environment(\.areControlsOff) private var isOff

    /// The space between the map and the sections beside it.
    private static let clear = WholeGridCorner.clear

    var body: some View {
        ZStack(alignment: .topLeading) {
            if let place = layout.mapFrame(at: scroll.offset, view: view) {
                map.frame(width: max(0, place.width - Self.clear), height: max(0, place.height - Self.clear))
                    .offset(x: place.minX + Self.clear, y: place.minY + Self.clear)
            }
        }
    }

    private var map: some View {
        GeometryReader { proxy in
            let definition = session.definition
            StaircasePicture(definition: definition, open: nil, highlighted: session.highlightedSections,
                             crossing: session.crossingSections, fills: true)
                .contentShape(.rect)
                .onTapGesture { point in
                    let boxes = StaircaseBoxes(definition: definition, filling: proxy.size)
                    if let section = boxes.section(at: point) { onChoose(section) }
                }
        }
        .padding(8)
        .background(isOff ? PageColor.offBack : PageColor.card, in: .rect(cornerRadius: 12))
        .saturation(isOff ? 0 : 1)
        .allowsHitTesting(!isOff)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Map of the grid")
    }
}
