// The "..." that always means there is more to do, and the tick circle of Select.

import SwiftUI

/// The look of "...": a grey circle of 34 points, 44 to tap. At the largest
/// text sizes it is the word "More".
struct MoreButtonLabel: View {
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        if typeSize.isAccessibilitySize {
            WideRowButtonLabel(title: "More")
        } else {
            Image(systemName: "ellipsis")
                .font(.system(size: 17, weight: .semibold))
                .foregroundStyle(PageColor.link)
                .frame(width: 34, height: 34)
                .background(Color(.tertiarySystemFill), in: .circle)
                .frame(width: 44, height: 44)
                .contentShape(.rect)
        }
    }
}

/// A word as a button across a row, or half of it, for the largest text sizes.
struct WideRowButtonLabel: View {
    let title: String

    var body: some View {
        Text(title)
            .fontWeight(.semibold)
            .foregroundStyle(PageColor.link)
            .fixedSize()
            .frame(maxWidth: .infinity, minHeight: 52)
            .contentShape(.rect)
            .dynamicTypeSize(...DynamicTypeSize.accessibility3)
    }
}

/// A row with "..." at its end, or with "More" under it at the largest text sizes.
struct MoreRow<Content: View, Choices: View>: View {
    /// What VoiceOver calls the button, such as "More for Chapter One".
    let moreLabel: String
    @ViewBuilder let content: Content
    @ViewBuilder let menu: Choices

    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        let layout = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: 4))
            : AnyLayout(HStackLayout(spacing: 4))
        layout {
            content
            Menu { menu } label: { MoreButtonLabel() }
                .accessibilityLabel(moreLabel)
        }
        .buttonStyle(.plain)
        .organizeRowInsets()
    }
}

/// The circle at the end of a row that can be selected.
struct SelectionCircle: View {
    let mark: Bubble.Mark
    @ScaledMetric(relativeTo: .body) private var size = 24.0

    var body: some View {
        Image(systemName: mark == .all ? "checkmark.circle.fill" : mark == .some ? "minus.circle.fill" : "circle")
            .resizable()
            .symbolRenderingMode(mark == .none ? .monochrome : .palette)
            .foregroundStyle(mark == .none ? PageColor.quietText : Color.white, PageColor.solid)
            .frame(width: min(size, 44), height: min(size, 44))
            .accessibilityHidden(true)
    }
}

extension View {
    /// The room around a row that ends in "...", whose circle has its own.
    func organizeRowInsets(leading: CGFloat = 20) -> some View {
        listRowInsets(EdgeInsets(top: 8, leading: leading, bottom: 8, trailing: 10))
    }
}
