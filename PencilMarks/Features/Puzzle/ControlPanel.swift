// The controls at the bottom of the puzzle screen, in reach of a thumb: two
// rows of three buttons, and the arrows to the other sections at the right.

import SwiftUI

/// The buttons and the arrows. A puzzle played whole has no arrows.
struct ControlPanel: View {
    let session: GridPuzzleSession
    /// Also the width and height of the arrows' cross.
    let height: CGFloat
    let isWholeGrid: Bool
    @Binding var tab: PuzzleTab
    let onWholeGrid: () -> Void

    var body: some View {
        HStack(spacing: ControlPanelMetrics.beforePad) {
            VStack(spacing: ControlPanelMetrics.gap) {
                HStack(spacing: ControlPanelMetrics.gap) {
                    wholeGrid
                    part(.clues, symbol: "text.bubble")
                    part(.matches, symbol: "tablecells")
                }
                HStack(spacing: ControlPanelMetrics.gap) {
                    part(.notes, symbol: "note.text")
                    HighlightButton(session: session, isLarge: false)
                    ToolMenu(session: session, isLarge: false)
                }
            }
            if !isWholeGrid {
                SectionPad(definition: session.definition, from: session.place.section, side: height,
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

    /// Shows a part in the box at the top. The one that shows is pale blue;
    /// solid blue is for what taps do.
    private func part(_ part: PuzzleTab, symbol: String) -> some View {
        let isShown = tab == part
        return Button { tab = part } label: {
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
