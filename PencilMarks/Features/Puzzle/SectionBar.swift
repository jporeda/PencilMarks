// The bar above the grid: which section is open, and Undo. The arrows to the other
// sections and the way to the whole grid are in `ControlPanel`.

import SwiftUI

/// Names the open section. At the largest text sizes it also opens the whole grid.
struct SectionBar: View {
    let session: GridPuzzleSession
    let room: PuzzleRoom
    let undone: UndoNotice
    let onWholeGrid: () -> Void

    var body: some View {
        if room.form == .card { large } else { usual }
    }

    private var name: String { session.definition.sectionName(session.place.section) }

    private var usual: some View {
        HStack(spacing: 0) {
            heading
            UndoButton(session: session, undone: undone)
                .frame(width: SectionBarMetrics.undo)
                .frame(maxHeight: SectionBarMetrics.undoHeight)
                .environment(\.smallWords, SmallWords(buttons: [(.undo, SectionBarMetrics.undo)], most: 13))
                .padding(.trailing, SectionBarMetrics.besideUndo)
        }
        .frame(maxHeight: .infinity)
        .background(PageColor.card, in: .rect(cornerRadius: 12))
        .padding(.horizontal, SectionBarMetrics.gap)
    }

    private var heading: some View {
        HStack(spacing: SectionBarMetrics.padding) {
            let side = SectionBarMetrics.picture(bar: room.sectionBar)
            StaircasePicture(definition: session.definition, open: session.place.section,
                             highlighted: session.highlightedSections, crossing: session.crossingSections)
                .frame(width: side, height: side)
            Text(name)
                .font(.system(size: room.sectionFont, weight: .bold))
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.leading, SectionBarMetrics.padding)
        .accessibilityElement()
        .accessibilityLabel(name)
        .accessibilityAddTraits(.isHeader)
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
