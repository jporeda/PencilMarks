// The circle that shows whether a row is chosen, and an item's row with it.

import SwiftUI

/// Whether something is chosen, for one puzzle or for several at once.
enum SelectionMark {
    case none
    /// Some of the chosen puzzles have it.
    case some
    case all
}

/// The circle of a row that can be selected.
struct SelectionCircle: View {
    let mark: SelectionMark
    @ScaledMetric(relativeTo: .body) private var size = 24.0

    var body: some View {
        Image(systemName: mark == .all ? "checkmark.circle.fill" : mark == .some ? "minus.circle.fill" : "circle")
            .resizable()
            .symbolRenderingMode(mark == .none ? .monochrome : .palette)
            .foregroundStyle(mark == .none ? PageColor.quietText : PageColor.solidText, PageColor.solid)
            .frame(width: min(size, 44), height: min(size, 44))
            .accessibilityHidden(true)
    }
}

/// How the buttons of a list row take taps.
struct SelectableRowTaps: ViewModifier {
    /// Whether the row is one button now, which ticks it.
    let isSelecting: Bool

    func body(content: Content) -> some View {
        if isSelecting {
            // In a list, the only button of a row in the usual style takes taps on all of the row, up to its edges.
            content.buttonStyle(.automatic).tint(.primary)
        } else {
            // Each button takes its own taps, not the whole row's.
            content.buttonStyle(.plain)
        }
    }
}

/// One item with its tick and icon. The whole row is the button and the name
/// wraps. Its words are grey while it is off.
struct ItemTickRow: View {
    let name: String
    let icon: ItemIcon
    let isTicked: Bool
    let toggle: () -> Void
    @Environment(\.isEnabled) private var isEnabled

    var body: some View {
        Button(action: toggle) {
            HStack(spacing: 12) {
                SelectionCircle(mark: isTicked ? .all : .none)
                ItemIconImage(icon: icon, name: name)
                Text(name)
                    .foregroundStyle(isEnabled ? Color.primary : Color.secondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .contentShape(.rect)
        }
        .accessibilityLabel(name)
        .accessibilityAddTraits(isTicked ? .isSelected : [])
    }
}
