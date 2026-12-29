// The card that shows a hint or what a check found, as a sheet over the
// Help page or over a full grid.

import SwiftUI

/// Shows a card's words and buttons and does what a button says. It goes
/// to its next step by itself.
struct HelpCard: View {
    let session: GridPuzzleSession
    let subject: HelpCardSubject
    /// Called after a button that ends the card. The grid is what to show next.
    let onLeave: () -> Void

    @State private var step = 1
    @State private var wordsHeight: CGFloat = 0
    @State private var buttonsHeight: CGFloat = 0
    @Environment(\.dynamicTypeSize) private var typeSize
    @AccessibilityFocusState private var isHeadingFocused: Bool

    var body: some View {
        let content = HelpCardContent(subject, step: step)
        ScrollView {
            words(of: content)
                .padding(20)
                .frame(maxWidth: .infinity, alignment: .leading)
                .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { wordsHeight = $0 }
        }
        .scrollBounceBehavior(.basedOnSize)
        .safeAreaInset(edge: .bottom, spacing: 0) {
            buttons(of: content)
                .padding(.horizontal, 20)
                .padding(.vertical, 8)
                .background(PageColor.card)
                .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { buttonsHeight = $0 }
        }
        .padding(.top, 12)
        .background(PageColor.card.ignoresSafeArea())
        .presentationDetents([.height(max(wordsHeight + buttonsHeight + 12, 200))])
        .presentationDragIndicator(.visible)
    }

    private func words(of content: HelpCardContent) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(content.heading)
                .font(.title2.bold())
                .accessibilityAddTraits(.isHeader)
                .accessibilityFocused($isHeadingFocused)
            if let line = content.boldLine { Text(line).bold() }
            ForEach(content.lines, id: \.self) { Text($0) }
            if let clue = session.clues.first(where: { $0.id == content.clueID }),
               let number = session.number(of: clue.id) {
                Text("\(number). \(clue.shownText)")
                    .font(.title3.weight(.semibold))
                    .padding(12)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(PageColor.reading)
                    .overlay(alignment: .leading) { PageColor.readingEdge.frame(width: 4) }
                    .clipShape(RoundedRectangle(cornerRadius: Corner.textCard))
            }
            // The largest text leaves no room for these between the buttons.
            if typeSize.isAccessibilitySize {
                ForEach(content.buttons.compactMap(\.caption), id: \.self) { Text($0).quietText() }
            }
        }
        .fixedSize(horizontal: false, vertical: true)
    }

    private func buttons(of content: HelpCardContent) -> some View {
        VStack(spacing: 8) {
            ForEach(Array(content.buttons.enumerated()), id: \.element.title) { index, button in
                Button(button.title) { perform(button.action) }
                    .buttonStyle(PageButtonStyle(kind: index == 0 ? .solid : .soft))
                    .disabled(button.action == .useHint && session.lock != nil)
                    .opacity(button.action == .useHint && session.lock != nil ? 0.4 : 1)
                    .accessibilityHint(button.caption ?? "")
                if let caption = button.caption, !typeSize.isAccessibilitySize {
                    Text(caption).quietText().multilineTextAlignment(.center).accessibilityHidden(true)
                }
            }
        }
    }

    private func perform(_ action: HelpCardAction) {
        switch action {
        case .nextStep:
            step += 1
            isHeadingFocused = true
            // The heading may read the same at the next step, so say what is new.
            if let line = HelpCardContent(subject, step: step).lines.last { PageAnnouncement.say(line) }
            return
        case .showWrongMark: session.showWrongMark()
        case .showWrongMatches: session.showWrongMatches()
        case let .show(squares): session.show(squares)
        case .useHint: session.useHint()
        case let .openHint(hint):
            session.asOneSave {
                if let id = hint.clueID { session.read(id) }
                session.open(hint.section)
            }
        case .backToGrid: break
        }
        onLeave()
    }
}
