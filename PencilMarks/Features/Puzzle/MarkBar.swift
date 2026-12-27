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
            SingleToolsMenu(session: session, isLarge: true)
            EverythingButton(session: session, isLarge: true)
        }
        .padding(.horizontal, 8)
    }
}

/// Makes taps go round: cross, match, blank.
struct EverythingButton: View {
    let session: GridPuzzleSession
    let isLarge: Bool

    var body: some View {
        let tool = MarkTool.everything
        let isChosen = session.tool == tool
        Button { session.choose(tool) } label: {
            ToolLabel(title: tool.title, symbol: tool.symbol, isChosen: isChosen, isLarge: isLarge)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(tool.title)
        .accessibilityAddTraits(isChosen ? .isSelected : [])
        .accessibilityHint("Taps make a cross, then a match, then clear the square")
    }
}

/// Opens the menu of tools that do one thing only, and shows the chosen one.
struct SingleToolsMenu: View {
    let session: GridPuzzleSession
    let isLarge: Bool

    /// What the button says while Everything is chosen.
    private static let menuTitle = "Just One"

    var body: some View {
        let chosen = session.tool == .everything ? nil : session.tool
        let title = chosen?.title ?? Self.menuTitle
        Menu {
            ForEach(MarkTool.single, id: \.self) { tool in
                Toggle(isOn: Binding { session.tool == tool } set: { _ in session.choose(tool) }) {
                    Label(tool.title, systemImage: tool.symbol)
                }
            }
        } label: {
            ToolLabel(title: title, symbol: chosen?.symbol ?? "chevron.up", isChosen: chosen != nil, isLarge: isLarge)
        }
        .menuOrder(.fixed)
        .buttonStyle(.plain)
        .accessibilityLabel(Self.menuTitle)
        .accessibilityValue(chosen?.title ?? "")
        .accessibilityInputLabels([title, Self.menuTitle])
        .accessibilityAddTraits(chosen != nil ? .isSelected : [])
        .accessibilityHint("Choose the one thing taps do")
    }
}

/// A tool's button: solid blue while it is chosen.
private struct ToolLabel: View {
    let title: String
    let symbol: String
    let isChosen: Bool
    let isLarge: Bool

    var body: some View {
        ControlLabel(title: title, symbol: symbol, isLarge: isLarge)
            .foregroundStyle(isChosen ? Color.white : PageColor.link)
            .controlBackground(isChosen ? PageColor.solid : PageColor.card, isLarge: isLarge)
    }
}

/// A symbol over a word, filling its button.
struct ControlLabel: View {
    let title: String
    let symbol: String
    let isLarge: Bool

    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        let scale = PuzzleRoom.buttonScale(textScale: PuzzleText.scale(typeSize))
        VStack(spacing: isLarge ? 3 : 1) {
            Image(systemName: symbol)
                .font(.system(size: isLarge ? 26 : 17, weight: .semibold))
                .frame(height: isLarge ? 32 : 20)
            Text(title)
                .font(.system(size: isLarge ? 26 : 15 * scale, weight: .semibold))
                .lineLimit(1)
                .minimumScaleFactor(0.6)
        }
        .padding(.horizontal, 3)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

extension View {
    /// The rounded shape of a button at the bottom of the screen.
    func controlBackground(_ color: Color, isLarge: Bool) -> some View {
        background(color, in: .rect(cornerRadius: isLarge ? 20 : 14)).contentShape(Rectangle())
    }
}
