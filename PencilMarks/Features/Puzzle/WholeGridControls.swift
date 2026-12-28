// The buttons and arrows in the whole grid's empty corner.

import SwiftUI

/// Everything in its place in the corner.
struct WholeGridControls: View {
    let session: GridPuzzleSession
    let layout: WholeGridCorner
    @Binding var labels: WholeGridLabels
    @Binding var tab: PuzzleTab
    let onCategory: () -> Void
    let onZoom: () -> Void

    var body: some View {
        ZStack(alignment: .topLeading) {
            Color.clear.allowsHitTesting(false)
            ForEach(layout.slots) { slot in
                WholeGridControlButton(control: slot.control, session: session, labels: $labels, tab: $tab, onCategory: onCategory, onZoom: onZoom)
                    .placed(slot.frame)
            }
            ForEach(SectionDirection.allCases, id: \.self) { direction in
                if let frame = layout.arrows[direction] {
                    SectionArrow(direction: direction, definition: session.definition, from: session.place.section, onMove: session.open)
                        .placed(frame)
                }
            }
        }
        .environment(\.smallWords, SmallWords(buttons: layout.slots.map { ($0.control, $0.frame.width) }))
        .frame(width: layout.size.width, height: layout.size.height)
        .accessibilityElement(children: .contain)
    }
}

private extension View {
    func placed(_ frame: CGRect) -> some View {
        self.frame(width: frame.width, height: frame.height).offset(x: frame.minX, y: frame.minY)
    }
}
