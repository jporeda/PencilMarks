// The bar at the bottom: Undo and Redo, and what a tap on a square does.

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

/// Undo, Redo, "Everything" and the menu of tools that do one thing only.
/// At the largest text sizes the buttons are larger, and Redo is in the
/// title bar's menu.
struct MarkBar: View {
    let session: GridPuzzleSession
    let isLarge: Bool

    @Environment(\.dynamicTypeSize) private var typeSize
    /// What the menu's button says while Everything is chosen.
    private static let menuTitle = "Just One"

    var body: some View {
        if isLarge { large } else { usual }
    }

    private var usual: some View {
        HStack(spacing: PuzzleRoom.gap) {
            button("Undo", symbol: "arrow.uturn.backward", isShown: session.canUndo) { session.undo() }
                .frame(width: 60)
            button("Redo", symbol: "arrow.uturn.forward", isShown: session.canRedo) { session.redo() }
                .frame(width: 60)
            Spacer(minLength: PuzzleRoom.gap)
            HStack(spacing: 0) {
                everything(radius: 16)
                singleTools(radius: 16)
            }
            .padding(2)
            .background(Color(.tertiarySystemFill), in: .rect(cornerRadius: 18))
            .frame(maxWidth: 240)
        }
        .padding(.horizontal, 8)
    }

    private var large: some View {
        HStack(spacing: 6) {
            button("Undo", symbol: "arrow.uturn.backward", isShown: session.canUndo) { session.undo() }
                .frame(width: 84)
            everything(radius: 20)
            singleTools(radius: 20)
                .frame(width: 118)
        }
        .padding(.horizontal, 8)
    }

    private func words(_ title: String, _ symbol: String) -> some View {
        let scale = PuzzleRoom.buttonScale(textScale: PuzzleText.scale(typeSize))
        return VStack(spacing: 3) {
            Image(systemName: symbol)
                .font(.system(size: isLarge ? 26 : 19, weight: .semibold))
                .frame(height: isLarge ? 32 : 22)
            Text(title)
                .font(.system(size: isLarge ? 26 : 15 * scale, weight: .semibold))
                .lineLimit(1)
                .minimumScaleFactor(0.6)
        }
        .padding(.horizontal, 2)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    /// Undo or Redo. Its place stays empty while there is nothing to do.
    @ViewBuilder
    private func button(_ title: String, symbol: String, isShown: Bool, action: @escaping () -> Void) -> some View {
        if isShown {
            Button(action: action) {
                words(title, symbol)
                    .foregroundStyle(PageColor.link)
                    .background(PageColor.card, in: .rect(cornerRadius: isLarge ? 20 : 16))
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(title)
        } else {
            Color.clear
        }
    }

    /// Taps go round: cross, match, blank.
    private func everything(radius: CGFloat) -> some View {
        let tool = MarkTool.everything
        let isChosen = session.tool == tool
        return Button { session.choose(tool) } label: {
            choice(tool.title, tool.symbol, isChosen: isChosen, radius: radius)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(tool.title)
        .accessibilityAddTraits(isChosen ? .isSelected : [])
        .accessibilityHint("Taps make a cross, then a match, then clear the square")
    }

    /// Opens the menu of tools that do one thing only, and shows the chosen one.
    private func singleTools(radius: CGFloat) -> some View {
        let chosen = session.tool == .everything ? nil : session.tool
        let title = chosen?.title ?? Self.menuTitle
        return Menu {
            ForEach(MarkTool.single, id: \.self) { tool in
                Toggle(isOn: Binding { session.tool == tool } set: { _ in session.choose(tool) }) {
                    Label(tool.title, systemImage: tool.symbol)
                }
            }
        } label: {
            choice(title, chosen?.symbol ?? "chevron.up", isChosen: chosen != nil, radius: radius)
        }
        .menuOrder(.fixed)
        .buttonStyle(.plain)
        .accessibilityLabel(Self.menuTitle)
        .accessibilityValue(chosen?.title ?? "")
        .accessibilityInputLabels([title, Self.menuTitle])
        .accessibilityAddTraits(chosen != nil ? .isSelected : [])
        .accessibilityHint("Choose the one thing taps do")
    }

    private func choice(_ title: String, _ symbol: String, isChosen: Bool, radius: CGFloat) -> some View {
        words(title, symbol)
            .foregroundStyle(isChosen ? Color.white : Color.primary)
            .background(isChosen ? PageColor.solid : isLarge ? PageColor.card : .clear, in: .rect(cornerRadius: radius))
            .contentShape(Rectangle())
    }
}
