// The row many finished puzzles fold to, on the home screen and on a series' page.

import SwiftUI

/// The row that shows and hides the finished puzzles.
struct FinishedPuzzlesRow: View {
    let count: Int
    @Binding var isOpen: Bool

    var body: some View {
        Button { isOpen.toggle() } label: {
            HStack(spacing: 8) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Finished").foregroundStyle(Color.primary)
                    Text("\(count) puzzles").quietText()
                }
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
                Image(systemName: isOpen ? "chevron.up" : "chevron.down")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(PageColor.quietText)
            }
            .contentShape(.rect)
        }
        .tint(.primary)
        .accessibilityLabel("Finished, \(count) puzzles")
        .accessibilityValue(isOpen ? "Shown" : "Hidden")
        .accessibilityHint(isOpen ? "Hides them" : "Shows them")
    }
}
