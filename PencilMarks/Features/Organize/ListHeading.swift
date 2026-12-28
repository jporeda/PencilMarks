// The heading of a list with a button beside it.

import SwiftUI

/// A group's heading, with a button at its end or, at the largest text sizes, under it.
struct ListHeading: View {
    let title: String
    /// The button's words, or nil for none.
    let action: String?
    /// The button is dimmed but keeps its room, so that no row under it moves.
    var isOff = false
    let onAction: () -> Void

    var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 12) {
                heading.fixedSize()
                Spacer(minLength: 0)
                button
            }
            VStack(alignment: .leading, spacing: 0) {
                heading
                button
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .textCase(nil)
    }

    private var heading: some View {
        Text(title)
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(PageColor.quietText)
            .fixedSize(horizontal: false, vertical: true)
            .accessibilityAddTraits(.isHeader)
    }

    @ViewBuilder private var button: some View {
        if let action {
            Button(action, action: onAction)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(PageColor.link)
                .fixedSize()
                .frame(minHeight: 44)
                .disabled(isOff)
                .opacity(isOff ? 0.4 : 1)
        }
    }
}
