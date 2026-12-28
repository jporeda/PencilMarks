// The buttons and arrows in the whole grid's empty corner.

import SwiftUI

/// Everything in its place in the corner.
struct WholeGridControls: View {
    let session: GridPuzzleSession
    let layout: WholeGridCorner
    /// The buttons at the top left, and not the ones in the corner.
    let isFirst: Bool
    @Binding var labels: WholeGridLabels
    @Binding var tab: PuzzleTab
    let onZoom: () -> Void

    var body: some View {
        ZStack(alignment: .topLeading) {
            Color.clear.allowsHitTesting(false)
            ForEach(layout.slots.filter { $0.isFirst == isFirst }) { slot in
                WholeGridControlButton(control: slot.control, session: session, labels: $labels, tab: $tab, onZoom: onZoom)
                    .environment(\.smallControlSide, slot.frame.width)
                    .frame(width: slot.frame.width, height: slot.frame.height)
                    .offset(x: slot.frame.minX, y: slot.frame.minY)
            }
            if !isFirst {
                SectionPad(definition: session.definition, from: session.place.section, size: layout.arrows.size,
                           onMove: session.open)
                    .offset(x: layout.arrows.minX, y: layout.arrows.minY)
            }
        }
        .frame(width: isFirst ? layout.firstSize.width : layout.size.width, height: isFirst ? layout.firstSize.height : layout.size.height)
        .accessibilityElement(children: .contain)
    }
}

extension EnvironmentValues {
    /// The width of a small button in the whole grid; nil for buttons of the usual size.
    @Entry var smallControlSide: CGFloat?
}
