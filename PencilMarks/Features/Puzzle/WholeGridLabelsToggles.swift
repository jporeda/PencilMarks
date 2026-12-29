// What chooses what is beside the whole grid: titles, icons and names.

import SwiftUI

/// Three switches in one control. Each is filled while it is on, and a tap changes only that one. They are
/// side by side where the control is wider than high, and otherwise over each other.
struct WholeGridLabelsToggles: View {
    @Binding var labels: WholeGridLabels
    let size: CGSize

    @Environment(\.areControlsOff) private var isOff
    @Environment(\.restingPlace) private var restingPlace

    /// How the control is cut into three.
    struct Cut: Equatable {
        let isStacked: Bool
        /// The size of each switch. They leave no room between them, so all of the control takes taps.
        let segment: CGSize
        let words: SmallWords

        init(_ size: CGSize) {
            let count = CGFloat(WholeGridLabels.each.count)
            isStacked = size.height > size.width
            segment = isStacked ? CGSize(width: size.width, height: size.height / count) : CGSize(width: size.width / count, height: size.height)
            // A line is about 1.2 times as high as its letters.
            let highest = (segment.height / 1.3 * 2).rounded(.down) / 2
            // Clear of the outline too.
            words = .own(.labels, width: segment.width - 4, most: min(SmallWords.usual, highest))
        }
    }

    var body: some View {
        let cut = Cut(size)
        let stack = cut.isStacked ? AnyLayout(VStackLayout(spacing: 0)) : AnyLayout(HStackLayout(spacing: 0))
        stack {
            ForEach(WholeGridLabels.each, id: \.self) { one in
                toggle(one, place: restingPlace(of: one, in: cut)).frame(width: cut.segment.width, height: cut.segment.height)
            }
        }
        .controlBackground(PageColor.card, isLarge: false)
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Beside the grid")
    }

    /// Where a switch takes taps while the control moves, from its own top left.
    private func restingPlace(of one: WholeGridLabels, in cut: Cut) -> CGRect? {
        guard let restingPlace, let index = WholeGridLabels.each.firstIndex(of: one) else { return nil }
        let rest = Cut(restingPlace.size)
        func origin(_ cut: Cut) -> CGPoint {
            CGPoint(x: cut.isStacked ? 0 : cut.segment.width * CGFloat(index), y: cut.isStacked ? cut.segment.height * CGFloat(index) : 0)
        }
        let from = origin(cut), to = origin(rest)
        return CGRect(origin: CGPoint(x: restingPlace.minX + to.x - from.x, y: restingPlace.minY + to.y - from.y), size: rest.segment)
    }

    private func toggle(_ one: WholeGridLabels, place: CGRect?) -> some View {
        let isOn = labels.contains(one), shape = RoundedRectangle(cornerRadius: Corner.labelSwitch)
        return Button { labels.formSymmetricDifference(one) } label: {
            ControlLabel(title: one.word, symbol: one.symbol, isLarge: false)
                .foregroundStyle(isOn ? PageColor.shownText : PageColor.link)
                .background {
                    if isOn {
                        shape.fill(isOff ? PageColor.offShown : PageColor.shown)
                            // An outline, so that being on doesn't depend on a shade of color.
                            .overlay { shape.strokeBorder(isOff ? PageColor.off : PageColor.shownText, lineWidth: 2) }
                            .padding(1)
                    }
                }
                .contentShape(RestingShape(place: place))
        }
        .buttonStyle(ControlButtonStyle())
        .accessibilityLabel(one.word)
        .accessibilityValue(isOn ? "On" : "Off")
        .accessibilityAddTraits(.isToggle)
    }
}

private extension WholeGridLabels {
    var symbol: String {
        switch self {
        case .titles: "textformat"
        case .icons: "star.square"
        default: "tag"
        }
    }
}
