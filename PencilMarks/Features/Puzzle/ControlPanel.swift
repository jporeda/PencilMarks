// The controls at the bottom of the puzzle screen, in reach of a thumb: two
// rows of three buttons, and the arrows to the other sections at the right.

import SwiftUI

/// The buttons and the arrows. A puzzle played whole has no arrows.
struct ControlPanel: View {
    let session: GridPuzzleSession
    /// Also the width and height of the arrows' cross.
    let height: CGFloat
    let isWholeGrid: Bool
    /// The whole grid shows in place of one section, so Zoom goes back to the open one.
    let isZoomShown: Bool
    @Binding var tab: PuzzleTab
    /// Goes to the whole grid, or from it to the open section.
    let onWholeGrid: () -> Void

    var body: some View {
        HStack(spacing: ControlPanelMetrics.beforePad) {
            VStack(spacing: ControlPanelMetrics.gap) {
                HStack(spacing: ControlPanelMetrics.gap) {
                    if isZoomShown { ZoomButton(session: session, action: onWholeGrid) } else { wholeGrid }
                    PartButton(part: .clues, symbol: "text.bubble", tab: $tab)
                    PartButton(part: .matches, symbol: "tablecells", tab: $tab)
                }
                HStack(spacing: ControlPanelMetrics.gap) {
                    PartButton(part: .notes, symbol: "note.text", tab: $tab)
                    HighlightButton(session: session, isLarge: false)
                    ToolMenu(session: session, isLarge: false)
                }
            }
            if !isWholeGrid {
                SectionPad(definition: session.definition, from: session.place.section, size: CGSize(width: height, height: height),
                           onMove: session.open)
            }
        }
        .frame(height: height)
        .padding(.horizontal, ControlPanelMetrics.margin)
    }

    private var wholeGrid: some View {
        Button(action: onWholeGrid) {
            ControlLabel(title: "Whole Grid", symbol: "square.grid.3x3", isLarge: false)
                .foregroundStyle(isWholeGrid ? PageColor.quietText : PageColor.link)
                .controlBackground(PageColor.card, isLarge: false)
        }
        .buttonStyle(.plain)
        // The puzzle's own grid is already all there is.
        .disabled(isWholeGrid)
        .accessibilityHint("Shows every section")
    }
}

/// Goes from the whole grid to the open section.
struct ZoomButton: View {
    let session: GridPuzzleSession
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            ControlLabel(title: "Zoom", symbol: "plus.magnifyingglass", isLarge: false)
                .foregroundStyle(PageColor.link)
                .controlBackground(PageColor.card, isLarge: false)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Zoom in on \(session.definition.sectionName(session.place.section))")
        .accessibilityInputLabels(["Zoom"])
        .accessibilityHint("Shows only this section")
    }
}

/// Shows a part in the box at the top. The one that shows is pale blue;
/// solid blue is for what taps do.
struct PartButton: View {
    let part: PuzzleTab
    let symbol: String
    @Binding var tab: PuzzleTab

    var body: some View {
        let isShown = tab == part
        Button { tab = part } label: {
            ControlLabel(title: part.rawValue, symbol: symbol, isLarge: false)
                .foregroundStyle(isShown ? PageColor.shownText : PageColor.link)
                .controlBackground(isShown ? PageColor.shown : PageColor.card, isLarge: false)
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isShown ? .isSelected : [])
        .accessibilityHint("Shows them above the grid")
    }
}

/// The spaces in the panel.
enum ControlPanelMetrics {
    static let gap: CGFloat = 6
    static let beforePad: CGFloat = 8
    static let margin: CGFloat = 8
}
