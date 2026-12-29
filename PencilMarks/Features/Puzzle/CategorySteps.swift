// What the pages about one category at a time share: the heading with its place among the others, and the row at the
// bottom that goes to the others.

import SwiftUI

/// The category's name and "1 of 4".
struct CategoryHeading: View {
    let categories: [PuzzleCategory]
    let index: Int

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 12) {
            Text(categories[index].name)
                .font(.title2.bold())
                .lineLimit(2, reservesSpace: false)
                .frame(maxWidth: .infinity, alignment: .leading)
                .accessibilityAddTraits(.isHeader)
            Text("\(index + 1) of \(categories.count)")
                .foregroundStyle(PageColor.quietText)
                .accessibilityLabel("Category \(index + 1) of \(categories.count)")
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
    }
}

/// Previous, Return and next, in reach of a thumb. The arrows go round, so neither is ever off.
struct CategorySteps: View {
    let categories: [PuzzleCategory]
    @Binding var index: Int
    let onClose: () -> Void

    var body: some View {
        HStack(spacing: 8) {
            step("Previous Category", symbol: "chevron.left", by: -1)
            Button("Return", action: onClose)
                .buttonStyle(PageButtonStyle(kind: .solid))
            step("Next Category", symbol: "chevron.right", by: 1)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 8)
    }

    private func step(_ title: String, symbol: String, by step: Int) -> some View {
        let next = (index + step + categories.count) % categories.count
        return Button { index = next } label: { Image(systemName: symbol).font(.system(size: 20, weight: .bold)) }
            .buttonStyle(PageButtonStyle(kind: .card))
            .accessibilityLabel(title)
            .accessibilityValue(categories[next].name)
    }
}
