// What is above the grid at the largest text sizes: one clue on a card,
// whose place a message takes until it is read.

import SwiftUI

/// The clue being read, with previous, next and More; or what just happened.
struct ClueCard: View {
    let session: GridPuzzleSession
    @Binding var page: PuzzlePage?

    @Environment(\.dynamicTypeSize) private var typeSize
    /// What the person's last tap did, when it is worth the clue's place.
    @State private var message: PuzzleStatus?

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            if session.check == .checking {
                CheckProgress(cancel: session.cancelCheck).font(.system(size: 22)).frame(maxHeight: .infinity)
            } else if session.check == .failed {
                words(CheckState.failedText)
            } else if let message {
                messageView(message)
            } else {
                clueView
            }
        }
        .padding(.leading, 20)
        .padding([.trailing, .vertical], 12)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(PageColor.card)
        .overlay(alignment: .leading) { PageColor.clueCardEdge.frame(width: 7) }
        .clipShape(.rect(cornerRadius: Corner.largeTextCard))
        .padding(.horizontal, 8)
        .onChange(of: session.status) { _, status in
            message = status.flatMap { Self.isWorthShowing($0, in: session) ? $0 : nil }
        }
        .onChange(of: session.place.clueID) { message = nil }
    }

    /// Whether a message is worth hiding the clue for. A plain mark isn't,
    /// nor is a chosen tool: the person sees them in the grid and the bar.
    static func isWorthShowing(_ status: PuzzleStatus, in session: GridPuzzleSession) -> Bool {
        if status.text == PuzzleWording.chosen(session.tool) { return false }
        guard status.offer == nil, let square = session.place.square else { return true }
        let wording = PuzzleWording(definition: session.definition)
        return status.text != wording.state(square, session.mark(at: square).mark)
    }

    private func words(_ text: String, largest: CGFloat = PuzzleRoom.largestClue) -> some View {
        let size = min(largest, PuzzleRoom.cardClueSize(textScale: PuzzleText.scale(typeSize)))
        return ScrollView {
            Text(text)
                .font(.system(size: size, weight: .semibold))
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .scrollBounceBehavior(.basedOnSize)
        // New words start at their first line.
        .id(text)
    }

    @ViewBuilder
    private func messageView(_ message: PuzzleStatus) -> some View {
        ViewThatFits(in: .vertical) {
            ForEach([40, 32], id: \.self) { size in
                Text(message.text)
                    .font(.system(size: size, weight: .semibold))
                    .fixedSize(horizontal: false, vertical: true)
            }
            words(message.text, largest: 28)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .contentShape(Rectangle())
            .onTapGesture { self.message = nil }
            .accessibilityAddTraits(.isButton)
            .accessibilityHint("Goes back to the clue")
        if let offer = message.offer {
            OfferButton(session: session, offer: offer, kind: .soft, isWide: true)
                .font(.system(size: 26))
        }
    }

    @ViewBuilder
    private var clueView: some View {
        if let index = session.clues.firstIndex(where: { $0.id == session.place.clueID }) {
            let clue = session.clues[index]
            words(clue.shownText)
                .accessibilityLabel("\(clue.kind.name) \(index + 1): \(clue.text)")
                .accessibilityValue(clue.stateWord)
            HStack(spacing: 8) {
                step("Previous Clue", symbol: "chevron.left", by: -1, isPossible: session.openClue(by: -1) != nil)
                Text("\(index + 1)/\(session.clues.count)")
                    .accessibilityLabel("\(index + 1) of \(session.clues.count)")
                    .font(.system(size: 24, weight: .semibold))
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                    .frame(maxWidth: .infinity)
                step("Next Clue", symbol: "chevron.right", by: 1, isPossible: session.openClue(by: 1) != nil)
                more { page = .clue(clue.id) }
                    .accessibilityLabel("More for \(clue.kind.name) \(index + 1)")
            }
        } else {
            words(session.clues.isEmpty ? "No clues in the app." : "Every clue is done.")
            HStack {
                Spacer()
                more { page = .allClues(.clues) }.accessibilityLabel("More, All Clues")
            }
        }
    }

    private func more(_ action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text("More")
                .font(.system(size: 28, weight: .semibold))
                .fixedSize()
                .padding(.horizontal, 18)
                .cardButton()
        }
        .buttonStyle(.plain)
    }

    private func step(_ label: String, symbol: String, by step: Int, isPossible: Bool) -> some View {
        Button { session.stepClue(by: step) } label: {
            Image(systemName: symbol)
                .font(.system(size: 24, weight: .semibold))
                .frame(width: PuzzleRoom.cardButtons)
                .cardButton()
        }
        .buttonStyle(.plain)
        .opacity(isPossible ? 1 : 0.35)
        .disabled(!isPossible)
        .accessibilityLabel(label)
    }
}

private extension View {
    /// Blue on pale blue, as high as every button of the card.
    func cardButton() -> some View {
        frame(height: PuzzleRoom.cardButtons)
            .foregroundStyle(PageColor.link)
            .background(PageColor.soft, in: .rect(cornerRadius: Corner.largeTextButton))
            .contentShape(Rectangle())
    }
}
