// The heading of a list with a button beside it.

import SwiftUI

/// A list's heading, with a button at its end or, at the largest text sizes, under it.
/// It has room for two lines of words from the start, so new words move no row.
struct ListHeading: View {
    let title: String
    /// The button's words, or nil for none.
    let action: String?
    /// The button is dimmed but keeps its room, so that no row under it moves.
    var isOff = false
    let onAction: () -> Void

    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        Group {
            if typeSize.isAccessibilitySize {
                VStack(alignment: .leading, spacing: 0) {
                    heading.fixedSize(horizontal: false, vertical: true)
                    button
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            } else {
                HStack(spacing: 12) {
                    // Without lines of its own it would make the row taller than the button.
                    Text("A\nA").font(Self.font).hidden().accessibilityHidden(true)
                        .frame(maxWidth: .infinity)
                        .overlay(alignment: .leading) { heading.lineLimit(2).minimumScaleFactor(0.6) }
                    button
                }
                .frame(minHeight: Self.buttonHeight)
            }
        }
        .textCase(nil)
    }

    private static let font = Font.subheadline.weight(.semibold)
    private static let buttonHeight: CGFloat = 44

    private var heading: some View {
        Text(title)
            .font(Self.font)
            .foregroundStyle(PageColor.quietText)
            .accessibilityAddTraits(.isHeader)
    }

    @ViewBuilder private var button: some View {
        if let action {
            Button(action, action: onAction)
                .font(Self.font)
                .foregroundStyle(PageColor.link)
                .fixedSize()
                .frame(minHeight: Self.buttonHeight)
                .disabled(isOff)
                .opacity(isOff ? 0.4 : 1)
        }
    }
}
