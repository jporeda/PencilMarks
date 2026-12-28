// What just happened, over the bottom of the clue box while the whole grid
// shows. It has no row of its own, so the grid gets that room.

import SwiftUI

/// The status row's words on a card that goes away by itself. A plain mark
/// says nothing, since the square shows it.
struct FloatingStatus: View {
    let session: GridPuzzleSession
    let touch: BoardTouch
    let height: CGFloat

    @State private var message: PuzzleStatus?
    /// The last check couldn't be done, and the person hasn't seen or closed that yet.
    @State private var hasFailed = false
    /// A check has gone on for long enough to say so.
    @State private var isWaiting = false

    /// How long a message stays: longer when there is a button to press.
    private static func time(for message: PuzzleStatus) -> Duration { message.offer == nil ? .seconds(4) : .seconds(10) }

    var body: some View {
        ZStack(alignment: .bottom) {
            if touch.press != nil || message != nil || isWaiting || hasFailed {
                HStack(spacing: 0) {
                    StatusRow(session: session, touch: touch)
                    if touch.press == nil, message != nil || hasFailed { close }
                }
                .frame(minHeight: height)
                .background(PageColor.card, in: .rect(cornerRadius: 16))
                .overlay { RoundedRectangle(cornerRadius: 16).stroke(PageColor.link.opacity(0.35)) }
                .shadow(color: .black.opacity(0.15), radius: 4, y: 1)
                // Under a finger that slides over the squares it is only words.
                .allowsHitTesting(touch.press == nil)
            }
        }
        .onChange(of: session.status) { _, status in
            message = status.flatMap { ClueCard.isWorthShowing($0, in: session) ? $0 : nil }
        }
        .onChange(of: session.place.clueID) { (message, hasFailed) = (nil, false) }
        .task(id: message) {
            guard let message else { return }
            // A cancelled wait means there is a newer message.
            guard (try? await Task.sleep(for: Self.time(for: message))) != nil else { return }
            self.message = nil
        }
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
