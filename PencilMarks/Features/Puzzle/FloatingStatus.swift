// What ends a puzzle, or a check that is running, over the bottom of the clue
// box. It has no row of its own, so the grid gets that room.

import SwiftUI

/// The status row's words on a card. Marks say nothing, since the squares show them.
struct FloatingStatus: View {
    let session: GridPuzzleSession
    /// Names the square under the finger, for a grid that may have no names beside it.
    let touch: BoardTouch?
    /// What Undo just brought back.
    let undone: UndoNotice

    private static let height: CGFloat = 48

    @State private var message: PuzzleStatus?
    /// The last check couldn't be done, and the person hasn't seen or closed that yet.
    @State private var hasFailed = false
    /// A check has gone on for long enough to say so.
    @State private var isWaiting = false

    var body: some View {
        ZStack(alignment: .bottom) {
            if touch?.press == nil, let text = undone.text {
                card { UndoneWords(text: text) }.allowsHitTesting(false)
            } else if touch?.press != nil || message != nil || isWaiting || hasFailed {
                card {
                    StatusRow(session: session, touch: touch)
                    if touch?.press == nil, message != nil || hasFailed { close }
                }
                // Under a finger that slides over the squares it is only words.
                .allowsHitTesting(touch?.press == nil)
            }
        }
        .onChange(of: session.status, initial: true) { _, status in
            message = status.flatMap { $0.isShown ? $0 : nil }
        }
        .onChange(of: session.place.clueID) { (message, hasFailed) = (nil, false) }
        .task(id: session.check == .failed) {
            hasFailed = session.check == .failed
            guard hasFailed, (try? await Task.sleep(for: .seconds(10))) != nil else { return }
            hasFailed = false
        }
        .task(id: session.check == .checking) {
            isWaiting = false
            guard session.check == .checking, (try? await Task.sleep(for: .milliseconds(500))) != nil else { return }
            isWaiting = true
        }
    }

    private func card(@ViewBuilder _ content: () -> some View) -> some View {
        HStack(spacing: 0, content: content)
            .frame(minHeight: Self.height)
            .background(PageColor.card, in: .rect(cornerRadius: 16))
            .overlay { RoundedRectangle(cornerRadius: 16).stroke(PageColor.link.opacity(0.35)) }
            .shadow(color: .black.opacity(0.15), radius: 4, y: 1)
    }

    private var close: some View {
        Button { (message, hasFailed) = (nil, false) } label: {
            Image(systemName: "xmark")
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(PageColor.quietText)
                .frame(width: 44, height: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Hide Message")
    }
}

/// What Undo brought back, in as many lines as it needs.
private struct UndoneWords: View {
    let text: String

    var body: some View {
        Text(text)
            .font(.system(size: 15))
            .fixedSize(horizontal: false, vertical: true)
            .padding(.horizontal, 14)
            .padding(.vertical, 5)
            .frame(maxWidth: .infinity, alignment: .leading)
    }
}
