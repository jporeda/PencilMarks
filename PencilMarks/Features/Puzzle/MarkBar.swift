// The bar at the bottom: Undo and Redo, and what the next tap does.

import SwiftUI

private extension MarkTool {
    var symbol: String {
        switch self {
        case .cross: "xmark"
        case .match: "circle.fill"
        case .clear: "eraser"
        }
    }
}

/// Undo, Redo and the marking tools. At the largest text sizes there are
/// four large buttons, and Redo is in the title bar's menu.
struct MarkBar: View {
    let session: GridPuzzleSession
    let isLarge: Bool

    @Environment(\.dynamicTypeSize) private var typeSize
    private static let tools: [MarkTool] = [.cross, .match, .clear]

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
            HStack(spacing: 0) { ForEach(Self.tools, id: \.self) { tool($0, radius: 16) } }
                .padding(2)
                .background(Color(.tertiarySystemFill), in: .rect(cornerRadius: 18))
                .frame(maxWidth: 300)
        }
        .padding(.horizontal, 8)
    }

    private var large: some View {
        HStack(spacing: 6) {
            button("Undo", symbol: "arrow.uturn.backward", isShown: session.canUndo) { session.undo() }
            ForEach(Self.tools, id: \.self) { tool($0, radius: 20) }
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

    private func tool(_ tool: MarkTool, radius: CGFloat) -> some View {
        let isChosen = session.tool == tool
        return Button { session.choose(tool) } label: {
            words(tool.title, tool.symbol)
                .foregroundStyle(isChosen ? Color.white : Color.primary)
                .background(isChosen ? PageColor.solid : isLarge ? PageColor.card : .clear, in: .rect(cornerRadius: radius))
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(tool.title)
        .accessibilityAddTraits(isChosen ? .isSelected : [])
        .accessibilityHint(tool == .cross ? "Taps cross out squares" : "Works for one tap")
    }
}
