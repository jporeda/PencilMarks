// The line above the bottom bar: the square under the finger, what just
// happened with at most one button, or a check that is running.

import SwiftUI

/// Says what is going on in the puzzle.
struct StatusRow: View {
    let session: GridPuzzleSession
    let touch: BoardTouch

    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        HStack(spacing: 12) {
            if let press = touch.press {
                words(nil, session.definition.pairName(press.square), size: 17)
            } else if session.check == .checking {
                CheckProgress(cancel: session.cancelCheck)
            } else if session.check == .failed {
                words(nil, CheckState.failedText, size: 15)
            } else if session.isFinished, session.status == nil || session.status?.offer == .checkMarks {
                finished
            } else if let status = session.status {
                words(status.title, status.text, size: status.offer == nil && status.title == nil ? 17 : 15)
                if let offer = status.offer { button(offer) }
            }
        }
        .padding(.horizontal, 14)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var finished: some View {
        HStack(spacing: 8) {
            Image(systemName: "checkmark.circle.fill").foregroundStyle(.green).accessibilityHidden(true)
            Text("Finished")
        }
        .font(font(17, weight: .semibold))
    }

    private func words(_ title: String?, _ text: String, size: CGFloat) -> some View {
        VStack(alignment: .leading, spacing: 1) {
            if let title { Text(title).font(font(size, weight: .bold)) }
            if !text.isEmpty { Text(text).font(font(size)) }
        }
        .fixedSize(horizontal: false, vertical: true)
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }

    private func button(_ offer: PuzzleOffer) -> some View {
        Button(offer.title) { session.accept(offer) }
            .font(font(15))
            .buttonStyle(PageButtonStyle(kind: offer == .checkMarks || offer == .markAsFinished ? .solid : .white,
                                         isWide: false))
            .frame(maxWidth: 190)
            .layoutPriority(1)
    }

    private func font(_ size: CGFloat, weight: Font.Weight = .regular) -> Font {
        .system(size: size * PuzzleRoom.buttonScale(textScale: PuzzleText.scale(typeSize)), weight: weight)
    }
}

/// A check that is taking a while: nothing for half a second, then
/// "Checking..." with Cancel, and after ten seconds a word about the wait.
struct CheckProgress: View {
    let cancel: () -> Void

    @State private var isShown = false
    @State private var isSlow = false

    var body: some View {
        HStack(spacing: 12) {
            if isShown {
                ProgressView()
                VStack(alignment: .leading, spacing: 1) {
                    Text("Checking...")
                    if isSlow { Text("This is taking longer than usual.").font(.subheadline) }
                }
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
                Button("Cancel", action: cancel)
                    .buttonStyle(PageButtonStyle(kind: .white, isWide: false))
                    .fixedSize()
            } else {
                Color.clear.frame(height: 1)
            }
        }
        .task {
            // A cancelled wait means the check is over, so nothing is left to show.
            do {
                try await Task.sleep(for: .milliseconds(500))
                isShown = true
                try await Task.sleep(for: .milliseconds(9500))
                isSlow = true
            } catch {}
        }
    }
}
