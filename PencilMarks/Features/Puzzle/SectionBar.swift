// The bar above the grid: which section is open, the way to the whole
// grid, and the arrows to the sections before and after.

import SwiftUI

/// Names the open section and moves between sections.
struct SectionBar: View {
    let session: GridPuzzleSession
    let room: PuzzleRoom
    let onWholeGrid: () -> Void

    var body: some View {
        if room.form == .card { large } else { usual }
    }

    private var name: String { session.definition.sectionName(session.place.section) }

    private var usual: some View {
        HStack(spacing: SectionBarMetrics.gap) {
            Button(action: onWholeGrid) {
                HStack(spacing: SectionBarMetrics.padding) {
                    StaircasePicture(definition: session.definition, open: session.place.section)
                        .frame(width: SectionBarMetrics.picture, height: SectionBarMetrics.picture)
                    VStack(alignment: .leading, spacing: 1) {
                        Text(name)
                            .font(.system(size: room.sectionFont, weight: .bold))
                            .foregroundStyle(.primary)
                            .fixedSize(horizontal: false, vertical: true)
                        Text("Whole Grid")
                            .font(.system(size: room.sectionFont * 15 / 17, weight: .medium))
                            .foregroundStyle(PageColor.link)
                    }
                    .multilineTextAlignment(.leading)
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                .padding(.horizontal, SectionBarMetrics.padding)
                .frame(maxHeight: .infinity)
                .background(PageColor.card, in: .rect(cornerRadius: 16))
                .contentShape(.rect(cornerRadius: 16))
            }
            .buttonStyle(.plain)
            .accessibilityHint("Shows every section")
            arrow("Previous Section", symbol: "chevron.left", step: -1)
            arrow("Next Section", symbol: "chevron.right", step: 1)
        }
        .padding(.horizontal, SectionBarMetrics.margin)
    }

    private func arrow(_ label: String, symbol: String, step: Int) -> some View {
        Button { session.stepSection(by: step) } label: {
            Image(systemName: symbol)
                .font(.system(size: 18, weight: .semibold))
                .foregroundStyle(PageColor.link)
                .frame(width: SectionBarMetrics.arrow, height: SectionBarMetrics.arrow)
                .background(PageColor.card, in: Circle())
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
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

/// The grid's sections as small boxes, with the open one filled in.
struct StaircasePicture: View {
    let definition: GridDefinition
    let open: GridBlock

    var body: some View {
        Canvas { context, size in
            let rows = definition.rowCategories, columns = definition.columnCategories
            let side = min(size.width, size.height) / CGFloat(max(3, columns.count))
            for section in definition.blocks {
                guard let row = rows.firstIndex(of: section.rowCategory),
                      let column = columns.firstIndex(of: section.columnCategory) else { continue }
                let box = Path(roundedRect: CGRect(x: side * CGFloat(column), y: side * CGFloat(row),
                                                   width: side, height: side).insetBy(dx: 1, dy: 1),
                               cornerRadius: side / 6)
                if section == open {
                    context.fill(box, with: .color(PageColor.link))
                } else {
                    context.stroke(box, with: .color(PageColor.quietText), lineWidth: 1.5)
                }
            }
        }
        .accessibilityHidden(true)
    }
}
