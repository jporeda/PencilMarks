// The buttons that mark a statement as true or false.

import SwiftUI

/// "True" and "False" for one statement. The one that is chosen is filled in;
/// tapping it again takes the mark away.
struct StatementButtons: View {
    let session: GridPuzzleSession
    let statement: Clue
    let number: Int
    /// The room at each side of the words, less in the clue box.
    var aroundWords: CGFloat = 14
    @Environment(\.areControlsOff) private var isOff

    var body: some View {
        HStack(spacing: 6) {
            button(.isTrue)
            button(.isFalse)
        }
        .changesPuzzle(session)
    }

    private func button(_ truth: StatementTruth) -> some View {
        let isChosen = statement.truth == truth
        return Button {
            session.setTruth(isChosen ? .notMarked : truth, id: statement.id)
        } label: {
            Text(truth.word)
                .font(.subheadline.weight(.semibold))
                .fixedSize()
                .foregroundStyle(isOff ? PageColor.off : isChosen ? PageColor.solidText : PageColor.link)
                .padding(.horizontal, aroundWords)
                .frame(minWidth: 44)
                .frame(height: 36)
                .background(isOff ? (isChosen ? PageColor.offShown : PageColor.offBack) : isChosen ? PageColor.solid : PageColor.soft, in: .rect(cornerRadius: Corner.statementButton))
                .frame(height: 44)
                .contentShape(Rectangle())
        }
        // Keeps a tap in a list from pressing the whole row.
        .buttonStyle(ControlButtonStyle())
        .accessibilityLabel("Statement \(number) is \(truth.word.lowercased())")
        .accessibilityAddTraits(isChosen ? .isSelected : [])
    }
}

/// Stands before a statement where a clue has its circle. Not a button.
struct StatementSymbol: View {
    var body: some View {
        Image(systemName: "quote.bubble")
            .foregroundStyle(PageColor.quietText)
            .accessibilityHidden(true)
    }
}
