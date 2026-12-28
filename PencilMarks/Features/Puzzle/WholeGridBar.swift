// What chooses the names or icons at the edges of the whole grid.

import SwiftUI

/// Names and Icons, of which at most one is on.
struct WholeGridButtons: View {
    let size: CGSize
    let isStacked: Bool
    @Binding var labels: WholeGridLabels

    var body: some View {
        let stack = isStacked ? AnyLayout(VStackLayout(spacing: WholeGridRoom.between))
            : AnyLayout(HStackLayout(spacing: WholeGridRoom.between))
        stack {
            Group {
                WholeGridLabelButton(title: "Names", kind: .names, symbol: "textformat", labels: $labels)
                WholeGridLabelButton(title: "Icons", kind: .icons, symbol: "star.square", labels: $labels)
            }
            .frame(width: size.width, height: size.height)
        }
    }
}

/// Names or Icons, filling the room it is given.
struct WholeGridLabelButton: View {
    let title: String
    let kind: WholeGridLabels
    let symbol: String
    @Binding var labels: WholeGridLabels

    var body: some View {
        let isOn = labels == kind
        Button { labels = labels.tapping(kind) } label: {
            // A tick, so that being on doesn't depend on color.
            ControlLabel(title: title, symbol: isOn ? "checkmark" : symbol, isLarge: false)
                .foregroundStyle(isOn ? PageColor.shownText : PageColor.link)
                .controlBackground(isOn ? PageColor.shown : PageColor.card, isLarge: false)
        }
        .buttonStyle(.plain)
        .labelsAccessibility(title, isOn: isOn)
    }
}

/// One of the whole grid's buttons, filling the room it is given.
struct WholeGridControlButton: View {
    let control: WholeGridCorner.Control
    let session: GridPuzzleSession
    @Binding var labels: WholeGridLabels
    @Binding var tab: PuzzleTab
    let onZoom: () -> Void

    var body: some View {
        switch control {
        case .names: WholeGridLabelButton(title: "Names", kind: .names, symbol: "textformat", labels: $labels)
        case .icons: WholeGridLabelButton(title: "Icons", kind: .icons, symbol: "star.square", labels: $labels)
        case .clues: PartButton(part: .clues, symbol: "text.bubble", tab: $tab)
        case .matches: PartButton(part: .matches, symbol: "tablecells", tab: $tab)
        case .notes: PartButton(part: .notes, symbol: "note.text", tab: $tab)
        case .zoom: ZoomButton(session: session, action: onZoom)
        case .highlight: HighlightButton(session: session, isLarge: false)
        case .tool: ToolMenu(session: session, isLarge: false)
        case .next:
            Button { session.stepSection(by: 1) } label: {
                ControlLabel(title: "Next", symbol: "arrow.forward.square", isLarge: false)
                    .foregroundStyle(PageColor.link)
                    .controlBackground(PageColor.card, isLarge: false)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Next Section")
        }
    }
}

/// Every button in two rows beside the arrows, in the same order as in a corner.
struct WholeGridPanel: View {
    let session: GridPuzzleSession
    /// The width of a button.
    let button: CGFloat
    /// Also the width and height of the arrows' cross.
    let height: CGFloat
    @Binding var labels: WholeGridLabels
    @Binding var tab: PuzzleTab
    let onZoom: () -> Void

    var body: some View {
        let controls = WholeGridCorner.Control.allCases.filter { $0 != .next }
        HStack(spacing: ControlPanelMetrics.beforePad) {
            VStack(spacing: ControlPanelMetrics.gap) {
                ForEach([Array(controls.prefix(4)), Array(controls.dropFirst(4))], id: \.self) { row in
                    HStack(spacing: ControlPanelMetrics.gap) {
                        ForEach(row, id: \.self) { control in
                            WholeGridControlButton(control: control, session: session, labels: $labels, tab: $tab, onZoom: onZoom)
                        }
                    }
                }
            }
            .environment(\.smallControlSide, button)
            SectionPad(definition: session.definition, from: session.place.section, side: height, onMove: session.open)
        }
        .frame(height: height)
        .padding(.horizontal, ControlPanelMetrics.margin)
    }
}

/// The row under a grid with no room for the buttons in its corner. The
/// small picture says which section is open, which may be out of view.
struct WholeGridStrip: View {
    let session: GridPuzzleSession
    let size: CGSize
    @Binding var labels: WholeGridLabels

    var body: some View {
        HStack(spacing: 0) {
            StaircasePicture(definition: session.definition, open: session.place.section,
                             highlighted: session.highlightedSections)
                .frame(width: size.height, height: size.height)
            Spacer(minLength: 0)
            WholeGridButtons(size: size, isStacked: false, labels: $labels)
        }
        .padding(.horizontal, WholeGridRoom.margin)
    }
}

/// Names, Icons, Zoom and the arrows at the largest text sizes, whose
/// bottom bar has no room for them.
struct WholeGridRow: View {
    let session: GridPuzzleSession
    @Binding var labels: WholeGridLabels
    let onZoom: () -> Void

    var body: some View {
        HStack(spacing: 8) {
            VStack(spacing: 6) {
                HStack(spacing: 6) {
                    button("Names", .names)
                    button("Icons", .icons)
                }
                Button(action: onZoom) { word("Zoom", isOn: false) }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Zoom in on \(session.definition.sectionName(session.place.section))")
            }
            SectionPad(definition: session.definition, from: session.place.section, side: WholeGridRoom.largeRow,
                       onMove: session.open)
        }
        .frame(height: WholeGridRoom.largeRow)
        .padding(.horizontal, WholeGridRoom.margin)
    }

    private func button(_ title: String, _ kind: WholeGridLabels) -> some View {
        let isOn = labels == kind
        return Button { labels = labels.tapping(kind) } label: { word(title, isOn: isOn) }
            .buttonStyle(.plain)
            .labelsAccessibility(title, isOn: isOn)
    }

    private func word(_ title: String, isOn: Bool) -> some View {
        HStack(spacing: 6) {
            if isOn { Image(systemName: "checkmark").accessibilityHidden(true) }
            Text(title).lineLimit(1).minimumScaleFactor(0.6)
        }
        .font(.system(size: 24, weight: .semibold))
        .foregroundStyle(isOn ? PageColor.shownText : PageColor.link)
        .padding(.horizontal, 6)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .controlBackground(isOn ? PageColor.shown : PageColor.card, isLarge: false)
    }
}

private extension View {
    func labelsAccessibility(_ title: String, isOn: Bool) -> some View {
        accessibilityLabel(title)
            .accessibilityAddTraits(isOn ? .isSelected : [])
            .accessibilityHint(isOn ? "Hides them" : "Shows \(title.lowercased()) beside the grid")
    }
}
