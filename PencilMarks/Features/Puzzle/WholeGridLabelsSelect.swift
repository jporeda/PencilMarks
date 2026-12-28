// What chooses what is beside the whole grid: titles only, with icons, or with names.

import SwiftUI

/// All three choices in one control, with the one that shows filled. They are side by side where
/// the control is wider than high, and otherwise over each other. A tap on one chooses it, and a
/// tap on the one that shows goes to the next, so that tapping in one place goes round.
struct WholeGridLabelsSelect: View {
    @Binding var labels: WholeGridLabels
    let size: CGSize

    @Environment(\.areControlsOff) private var isOff
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    /// How the control is cut into three.
    struct Cut: Equatable {
        let isStacked: Bool
        /// The size of each choice. They leave no room between them, so all of the control takes taps.
        let segment: CGSize
        let words: SmallWords

        @MainActor init(_ size: CGSize) {
            let count = CGFloat(WholeGridLabels.round.count)
            isStacked = size.height > size.width
            segment = isStacked ? CGSize(width: size.width, height: size.height / count) : CGSize(width: size.width / count, height: size.height)
            // A line is about 1.2 times as high as its letters.
            let highest = (segment.height / 1.3 * 2).rounded(.down) / 2
            // Clear of the outline too.
            words = .own(.labels, width: segment.width - 4, most: min(SmallWords.usual, highest))
        }
    }

    var body: some View {
        let cut = Cut(size), current = WholeGridLabels.round.firstIndex(of: labels) ?? 0
        let stack = cut.isStacked ? AnyLayout(VStackLayout(spacing: 0)) : AnyLayout(HStackLayout(spacing: 0))
        stack {
            ForEach(WholeGridLabels.round, id: \.self) { choice in
                button(choice).frame(width: cut.segment.width, height: cut.segment.height)
            }
        }
        .background(alignment: .topLeading) {
            RoundedRectangle(cornerRadius: 9)
                .fill(isOff ? PageColor.offShown : PageColor.shown)
                // An outline, so that being on doesn't depend on a shade of color.
                .overlay { RoundedRectangle(cornerRadius: 9).strokeBorder(isOff ? PageColor.off : PageColor.shownText, lineWidth: 2) }
                .padding(1)
                .frame(width: cut.segment.width, height: cut.segment.height)
                .offset(x: cut.isStacked ? 0 : cut.segment.width * CGFloat(current), y: cut.isStacked ? cut.segment.height * CGFloat(current) : 0)
                .animation(reduceMotion ? nil : .snappy(duration: 0.2), value: current)
        }
        .environment(\.smallWords, cut.words)
        .controlBackground(PageColor.card, isLarge: false)
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Beside the grid")
    }

    private func button(_ choice: WholeGridLabels) -> some View {
        let isOn = choice == labels
        return Button {
            labels = labels.choosing(choice)
            // Another choice says itself that it is selected now.
            if isOn { AccessibilityNotification.Announcement(labels.spoken).post() }
        } label: {
            ControlLabel(title: choice.word, symbol: choice.symbol, isLarge: false)
                .foregroundStyle(isOn ? PageColor.shownText : PageColor.link)
                .contentShape(Rectangle())
        }
        .buttonStyle(ControlButtonStyle())
        .accessibilityLabel(choice.word)
        .accessibilityAddTraits(isOn ? .isSelected : [])
        .accessibilityHint(isOn ? "Changes to \(labels.next.spoken.lowercased())" : "Shows \(choice.spoken.lowercased())")
    }
}

private extension WholeGridLabels {
    var symbol: String {
        switch self {
        case .none: "textformat"
        case .icons: "star.square"
        case .names: "tag"
        }
    }
}
