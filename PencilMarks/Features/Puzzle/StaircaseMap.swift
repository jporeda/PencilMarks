// A small picture of the grid's sections, for larger text.

import SwiftUI

/// Where each section is in a picture of the staircase. Pure maths.
struct StaircaseBoxes {
    let definition: GridDefinition
    /// The size of one section's box.
    let box: CGSize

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
}

/// The grid's sections as small boxes: the open one, if it is given, filled in, those with a
/// name of the clue being read outlined in orange, and those where its names
/// cross in pink, which are also tinted so that it doesn't depend on the color.
struct StaircasePicture: View {
    let definition: GridDefinition
    let open: GridBlock?
    let highlighted: Set<GridBlock>
    let crossing: Set<GridBlock>

    var body: some View {
        Canvas { context, size in
            let boxes = StaircaseBoxes(definition: definition, squaresIn: size)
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
                    context.fill(box, with: .color(BoardColor.mapCrossing))
                    context.stroke(box, with: .color(PageColor.crossing), lineWidth: 3)
                } else if highlighted.contains(section) {
                    context.stroke(box, with: .color(PageColor.readingEdge), lineWidth: 3)
                } else {
                    context.stroke(box, with: .color(BoardColor.mapLine), lineWidth: 1)
                }
            }
        }
        .accessibilityHidden(true)
    }
}
