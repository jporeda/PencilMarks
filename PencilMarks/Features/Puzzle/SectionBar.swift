// The bar above the grid: which section is open, and the way to the whole grid. The
// arrows to the other sections are in `ControlPanel`.

import SwiftUI

/// Names the open section, and opens the whole grid.
struct SectionBar: View {
    let session: GridPuzzleSession
    let room: PuzzleRoom
    let onWholeGrid: () -> Void
    @Environment(\.areControlsOff) private var isOff

    var body: some View {
        if room.form == .card { large } else { usual }
    }

    private var name: String { session.definition.sectionName(session.place.section) }

    private var usual: some View {
        HStack(spacing: SectionBarMetrics.beforeButton) {
            heading
                .background(PageColor.card, in: .rect(cornerRadius: Corner.sectionBar))
            wholeGrid
                .frame(width: SectionBarMetrics.button)
                .environment(\.smallWords, SmallWords(words: ["Zoom Out"], width: SectionBarMetrics.button))
        }
        .frame(maxHeight: .infinity)
        .padding(.horizontal, SectionBarMetrics.gap)
    }

    private var wholeGrid: some View {
        Button(action: onWholeGrid) {
            ControlLabel(title: "Zoom Out", symbol: "minus.magnifyingglass", isLarge: false)
                .foregroundStyle(PageColor.link)
                .controlBackground(PageColor.card, isLarge: false)
        }
        .buttonStyle(ControlButtonStyle())
        .disabled(isOff)
        .accessibilityHint("Shows every section")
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
        .padding(.trailing, SectionBarMetrics.padding - SectionBarMetrics.beforeButton)
        .frame(maxHeight: .infinity)
        // VoiceOver outlines the whole card, not only the name and picture.
        .contentShape(.accessibility, .rect(cornerRadius: Corner.sectionBar))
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
                .background(PageColor.card, in: .rect(cornerRadius: Corner.largeSectionBar))
                .accessibilityElement()
                .accessibilityLabel(name)
                .accessibilityAddTraits(.isHeader)
                .accessibilityAdjustableAction { session.stepSection(by: $0 == .increment ? 1 : -1) }
            Button(action: onWholeGrid) {
                Text("Zoom Out")
                    .font(.system(size: 22, weight: .semibold))
                    .foregroundStyle(PageColor.link)
                    .frame(width: SectionBarMetrics.largeButton)
                    .frame(maxHeight: .infinity)
                    .background(PageColor.card, in: .rect(cornerRadius: Corner.largeSectionBar))
                    .contentShape(.rect(cornerRadius: Corner.largeSectionBar))
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, SectionBarMetrics.gap)
    }
}
