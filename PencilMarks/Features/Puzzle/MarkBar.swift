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
                .foregroundStyle(PageColor.solidText)
                .controlBackground(PageColor.solid, isLarge: isLarge)
        }
        .menuOrder(.fixed)
        .buttonStyle(ControlButtonStyle())
        .changesPuzzle(session)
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
        .buttonStyle(ControlButtonStyle())
        .accessibilityAddTraits(isOn ? .isSelected : [])
        .accessibilityHint(isOn ? "Clears the highlight of the names in the clue" : "Highlights the names in the clue")
    }
}

/// A symbol over a word, filling its button.
struct ControlLabel: View {
    let title: String
    let symbol: String?
    /// A number beside the symbol; 0 shows none.
    var count = 0
    let isLarge: Bool

    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.smallWords) private var small
    @Environment(\.areControlsOff) private var isOff

    var body: some View {
        let scale = PuzzleRoom.buttonScale(textScale: PuzzleText.scale(typeSize))
        let isAlone = small?.isSymbolsOnly == true
        Group {
            if small != nil, !isAlone {
                // A low button has only its word.
                ViewThatFits(in: .vertical) {
                    content(scale: scale, isAlone: false).padding(.vertical, 3)
                    word(scale: scale)
                }
            } else {
                content(scale: scale, isAlone: isAlone)
            }
        }
        .padding(.horizontal, small == nil ? 3 : 1)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .modifier(GreyWhenOff(isOff: isOff))
    }

    private func content(scale: CGFloat, isAlone: Bool) -> some View {
        VStack(spacing: isLarge ? 3 : 1) {
            // Names has a symbol only where there is no room for its word.
            if let symbol = symbol ?? (isAlone ? "tag" : nil) {
                HStack(spacing: 3) {
                    Image(systemName: symbol)
                    if count > 0, !isAlone { Text("\(count)").monospacedDigit() }
                }
                .font(.system(size: isLarge ? 26 : isAlone ? 16 : 17, weight: .semibold))
                .frame(height: isLarge ? 32 : 20)
                .accessibilityLabel(isAlone ? title : "")
                .accessibilityHidden(!isAlone)
            }
            if !isAlone { word(scale: scale) }
        }
    }

    private func word(scale: CGFloat) -> some View {
        Text(title)
            .font(.system(size: isLarge ? 26 : small?.size ?? 15 * scale, weight: .semibold))
            .fontWidth(Font.Width(Font.Width.condensed.value * (small?.narrowness ?? 0)))
            .lineLimit(1)
            .minimumScaleFactor(0.6)
    }
}

/// Draws a control's words and symbol grey while it is off, and otherwise in the button's own color.
private struct GreyWhenOff: ViewModifier {
    let isOff: Bool

    func body(content: Content) -> some View {
        // Not one style for both: `.foreground` would be black, whatever the button chose.
        if isOff { content.foregroundStyle(PageColor.off) } else { content }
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
    @Environment(\.smallWords) private var small
    @Environment(\.areControlsOff) private var isOff
    @Environment(\.restingPlace) private var restingPlace

    func body(content: Content) -> some View {
        let round: CGFloat = isLarge ? Corner.largeControl : small == nil ? Corner.control : Corner.smallControl
        let shown = !isOff ? color : color == PageColor.shown ? PageColor.offShown : PageColor.offBack
        return content.background(shown, in: .rect(cornerRadius: round))
            .contentShape(RestingShape(place: restingPlace))
    }
}
