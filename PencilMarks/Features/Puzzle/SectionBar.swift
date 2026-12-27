// The bar above the grid: which section is open. The arrows to the other
// sections and the way to the whole grid are in `ControlPanel`.

import SwiftUI

/// Names the open section. At the largest text sizes it also opens the whole grid.
struct SectionBar: View {
    let session: GridPuzzleSession
    let room: PuzzleRoom
    let onWholeGrid: () -> Void

    var body: some View {
        if room.form == .card { large } else { usual }
    }

    private var name: String { session.definition.sectionName(session.place.section) }

    private var usual: some View {
        HStack(spacing: SectionBarMetrics.padding) {
            let side = SectionBarMetrics.picture(bar: room.sectionBar)
            StaircasePicture(definition: session.definition, open: session.place.section,
                             highlighted: session.highlightedSections)
                .frame(width: side, height: side)
            Text(name)
                .font(.system(size: room.sectionFont, weight: .bold))
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.horizontal, SectionBarMetrics.padding)
        .frame(maxHeight: .infinity)
        .background(PageColor.card, in: .rect(cornerRadius: 12))
        .accessibilityElement()
        .accessibilityLabel(name)
        .accessibilityAddTraits(.isHeader)
        .padding(.horizontal, SectionBarMetrics.gap)
    }

    private var large: some View {
        HStack(spacing: SectionBarMetrics.gap) {
            Text(name)
                .font(.system(size: room.sectionFont, weight: .bold))
                .fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, SectionBarMetrics.padding)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
                .background(PageColor.card, in: .rect(cornerRadius: 16))
                .accessibilityElement()
                .accessibilityLabel(name)
                .accessibilityAddTraits(.isHeader)
                .accessibilityAdjustableAction { session.stepSection(by: $0 == .increment ? 1 : -1) }
            Button(action: onWholeGrid) {
                Text("Whole Grid")
                    .font(.system(size: 22, weight: .semibold))
                    .foregroundStyle(PageColor.link)
                    .frame(width: SectionBarMetrics.largeButton)
                    .frame(maxHeight: .infinity)
                    .background(PageColor.card, in: .rect(cornerRadius: 16))
                    .contentShape(.rect(cornerRadius: 16))
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, SectionBarMetrics.gap)
    }
}

/// The grid's sections as small boxes: the open one filled in, and those
/// with a name of the clue being read outlined in orange.
struct StaircasePicture: View {
    let definition: GridDefinition
    let open: GridBlock
    let highlighted: Set<GridBlock>

    var body: some View {
        Canvas { context, size in
            let rows = definition.rowCategories, columns = definition.columnCategories
            let side = min(size.width, size.height) / CGFloat(max(3, columns.count))
            for section in definition.blocks {
                guard let row = rows.firstIndex(of: section.rowCategory),
                      let column = columns.firstIndex(of: section.columnCategory) else { continue }
                let box = Path(roundedRect: CGRect(x: side * CGFloat(column), y: side * CGFloat(row),
                                                   width: side, height: side).insetBy(dx: 2, dy: 2),
                               cornerRadius: side / 6)
                if section == open {
                    context.fill(box, with: .color(PageColor.link))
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
