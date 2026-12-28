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

/// The grid's sections as small boxes: the open one filled in, those with a
/// name of the clue being read outlined in orange, and those where its names
/// cross in pink, which are also tinted so that it doesn't depend on the color.
struct StaircasePicture: View {
    let definition: GridDefinition
    let open: GridBlock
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
                    if crossing.contains(section) { context.stroke(box, with: .color(PageColor.crossing), lineWidth: 3) }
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

/// Fills the places of a sliding grid that have no section. The one most in
/// view is a map: tapping a section there opens it. The others are quiet ground.
struct StaircaseMaps: View {
    let session: GridPuzzleSession
    let layout: LabeledGridLayout
    /// How much of the squares shows, and how far they have slid.
    let view: CGSize
    let scroll: BoardScrollState

    /// The space between a map and the sections beside it.
    private static let clear: CGFloat = 4

    var body: some View {
        let count = layout.columns, part = layout.part
        let map = layout.mapFrame(at: scroll.offset, view: view)
        ZStack(alignment: .topLeading) {
            ForEach(0..<count, id: \.self) { row in
                ForEach(0..<count, id: \.self) { column in
                    if row + column >= count {
                        let whole = CGRect(x: part.width * CGFloat(column), y: part.height * CGFloat(row), width: part.width, height: part.height)
                        let isMap = row + column == count && map.map { $0.intersects(whole.insetBy(dx: 1, dy: 1)) } == true
                        let frame = isMap ? map ?? whole : whole
                        place(isMap: isMap)
                            .frame(width: max(0, frame.width - Self.clear), height: max(0, frame.height - Self.clear))
                            .offset(x: frame.minX + Self.clear, y: frame.minY + Self.clear)
                    }
                }
            }
        }
    }

    @ViewBuilder private func place(isMap: Bool) -> some View {
        let ground = RoundedRectangle(cornerRadius: 12).fill(PageColor.card.opacity(isMap ? 1 : 0.55))
        if isMap {
            GeometryReader { proxy in
                let definition = session.definition
                StaircasePicture(definition: definition, open: session.place.section, highlighted: session.highlightedSections,
                                 crossing: session.crossingSections, fills: true)
                    .contentShape(.rect)
                    .onTapGesture { point in
                        let boxes = StaircaseBoxes(definition: definition, filling: proxy.size)
                        if let section = boxes.section(at: point) { session.open(section) }
                    }
            }
            .padding(8)
            .background { ground }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Map of the grid")
            .accessibilityValue("\(session.definition.sectionName(session.place.section)) is open")
        } else {
            ground.accessibilityHidden(true)
        }
    }
}
