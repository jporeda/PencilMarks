// The buttons that say what a tap on a square does, and the bar that holds
// them at the largest text sizes.

import SwiftUI

private extension MarkTool {
    var symbol: String {
        switch self {
        case .everything: "arrow.triangle.2.circlepath"
        case .cross: "xmark"
        case .match: "circle.fill"
        case .clear: "eraser"
        }
    }
}

/// The bottom bar at the largest text sizes.
struct MarkBar: View {
    let session: GridPuzzleSession

    var body: some View {
        HStack(spacing: 6) {
            HighlightButton(session: session, isLarge: true)
            ToolMenu(session: session, isLarge: true)
        }
        .padding(.horizontal, 8)
    }
}

/// Shows what a tap on a square does, and opens the menu to choose it:
/// one thing only, or everything in turn.
struct ToolMenu: View {
    let session: GridPuzzleSession
    let isLarge: Bool

    var body: some View {
        let chosen = session.tool
        Menu {
            ForEach(MarkTool.single + [.everything], id: \.self) { tool in
                Toggle(isOn: Binding { session.tool == tool } set: { _ in session.choose(tool) }) {
                    Label(tool.title, systemImage: tool.symbol)
                }
            }
        } label: {
            ControlLabel(title: chosen.title, symbol: chosen.symbol, isLarge: isLarge)
                .foregroundStyle(.white)
                .controlBackground(PageColor.solid, isLarge: isLarge)
        }
        .menuOrder(.fixed)
        .buttonStyle(.plain)
        .accessibilityLabel("What Taps Do")
        .accessibilityValue(chosen.title)
        .accessibilityInputLabels([chosen.title, "What Taps Do"])
        .accessibilityHint("Choose cross, match, clear or everything in turn")
    }
}

/// Clears the highlight from everything the clue being read names, or
/// brings it back. Pale blue while there is a highlight.
struct HighlightButton: View {
    let session: GridPuzzleSession
    let isLarge: Bool

    var body: some View {
        let isOn = !session.highlightedItems.isEmpty
        Button { session.isHighlighting.toggle() } label: {
            ControlLabel(title: "Highlight", symbol: "highlighter", isLarge: isLarge)
                .foregroundStyle(isOn ? PageColor.shownText : PageColor.link)
                .controlBackground(isOn ? PageColor.shown : PageColor.card, isLarge: isLarge)
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isOn ? .isSelected : [])
        .accessibilityHint(isOn ? "Clears the highlight of the names in the clue" : "Highlights the names in the clue")
    }
}

/// A symbol over a word, filling its button.
struct ControlLabel: View {
    let title: String
    let symbol: String
    let isLarge: Bool

    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.smallControlSide) private var smallSide

    var body: some View {
        let scale = PuzzleRoom.buttonScale(textScale: PuzzleText.scale(typeSize))
        VStack(spacing: isLarge ? 3 : 1) {
            Image(systemName: symbol)
                .font(.system(size: isLarge ? 26 : 17, weight: .semibold))
                .frame(height: isLarge ? 32 : 20)
            Text(title)
                // A small button's word is as large as "Highlight" can be in it.
                .font(.system(size: isLarge ? 26 : smallSide.map { min(15, $0 * 0.255) } ?? 15 * scale, weight: .semibold))
                // Narrower letters, so that they can be larger.
                .fontWidth(smallSide.map { $0 < 64 } == true ? .condensed : .standard)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
        }
        .padding(.horizontal, smallSide == nil ? 3 : 1)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

extension View {
    /// The rounded shape of a button at the bottom of the screen.
    func controlBackground(_ color: Color, isLarge: Bool) -> some View {
        modifier(ControlBackground(color: color, isLarge: isLarge))
    }
}

private struct ControlBackground: ViewModifier {
    let color: Color
    let isLarge: Bool
    @Environment(\.smallControlSide) private var smallSide

    func body(content: Content) -> some View {
        content.background(color, in: .rect(cornerRadius: isLarge ? 20 : smallSide == nil ? 14 : 10))
            .contentShape(Rectangle())
    }
}
