// What is under the grid when there is no room for a list: one row of
// buttons and the clue being read.

import SwiftUI

/// One clue, with the ways to the others.
struct ShortClueArea: View {
    let session: GridPuzzleSession
    @Binding var page: PuzzlePage?

    var body: some View {
        VStack(spacing: 0) {
            buttons
            if let index = session.clues.firstIndex(where: { $0.id == session.place.clueID }) {
                clue(session.clues[index], number: index + 1)
            } else {
                Text("No clues in the app. You can add them in All Clues.")
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(14)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                    .background(PageColor.card)
            }
        }
    }

    private var buttons: some View {
        HStack(spacing: 8) {
            if let shortcut = session.clueShortcut {
                ClueRowButton(title: shortcut.title) { session.read(shortcut.clueID) }
                Spacer(minLength: 0)
            }
            ClueRowButton(title: "Matches") { page = .allClues(.matches) }
            Spacer(minLength: 0)
            ClueRowButton(title: "All Clues") { page = .allClues(.clues) }
        }
        .font(.subheadline.weight(.semibold))
        // Larger, the three don't fit side by side.
        .dynamicTypeSize(...DynamicTypeSize.xLarge)
        .padding(.horizontal, 16)
        .background(Color(.tertiarySystemFill))
    }

    private func clue(_ clue: Clue, number: Int) -> some View {
        HStack(alignment: .top, spacing: 0) {
            ClueCircle(session: session, clue: clue, number: number, isLabelled: true)
            ScrollView {
                VStack(alignment: .leading, spacing: 6) {
                    Button { page = .clue(clue.id, withMore: false) } label: { words(clue, number: number) }
                        .buttonStyle(.plain)
                        .accessibilityLabel("Clue \(number): \(clue.text)")
                        .accessibilityValue(clue.state.word)
                        .accessibilityHint("Opens the clue, with Partly Done and its note")
                    if session.hasSeveralSections(clue) { CluePairButtons(session: session, clue: clue) }
                }
                .padding(.vertical, 6)
            }
            .scrollBounceBehavior(.basedOnSize)
            // A new clue starts at its first line.
            .id(clue.id)
            VStack(spacing: 0) {
                arrow("Previous Clue", symbol: "chevron.up", step: -1, isShown: number > 1)
                arrow("Next Clue", symbol: "chevron.down", step: 1, isShown: number < session.clues.count)
            }
        }
        .frame(maxHeight: .infinity, alignment: .top)
        .background(PageColor.reading)
        .overlay(alignment: .leading) { PageColor.readingEdge.frame(width: 4) }
    }

    private func words(_ clue: Clue, number: Int) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text("\(number). \(clue.text)").font(.title3.weight(.semibold))
            if clue.state == .partlyDone {
                Text(clue.state.word).font(.subheadline.weight(.semibold)).foregroundStyle(PageColor.quietText)
            }
        }
        .multilineTextAlignment(.leading)
        .fixedSize(horizontal: false, vertical: true)
        .frame(maxWidth: .infinity, minHeight: 44, alignment: .topLeading)
        .contentShape(Rectangle())
    }

    /// An arrow, whose place stays empty at the first and the last clue.
    private func arrow(_ label: String, symbol: String, step: Int, isShown: Bool) -> some View {
        Group {
            if isShown {
                Button { session.stepClue(by: step) } label: {
                    Image(systemName: symbol)
                        .font(.system(size: 17, weight: .semibold))
                        .foregroundStyle(PageColor.link)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(label)
            } else {
                Color.clear
            }
        }
        .frame(width: 44)
        .frame(minHeight: 28, maxHeight: 48)
    }
}
