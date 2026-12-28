// A puzzle that can be looked at but not changed: the line that says why,
// and how a control that would change it looks meanwhile.

import SwiftUI

/// The line at the top of a puzzle that another device or a newer version
/// of the app changed in a way this one must not write over. It stays for
/// as long as that holds, and takes room of its own, so nothing is under it.
struct PuzzleLockLine: View {
    let lock: PuzzleLock

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Image(systemName: "lock.fill").accessibilityHidden(true)
            Text(lock.message).fixedSize(horizontal: false, vertical: true)
        }
        .font(.footnote)
        .foregroundStyle(Color.primary)
        .padding(.horizontal, 12)
        .padding(.vertical, 6)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(PageColor.shown, ignoresSafeAreaEdges: [])
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("puzzleLock")
    }
}

/// The same line for a series that a newer version of the app changed.
struct SeriesLockLine: View {
    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Image(systemName: "lock.fill").accessibilityHidden(true)
            Text(StoredFormat.seriesMessage).fixedSize(horizontal: false, vertical: true)
        }
        .font(.footnote)
        .foregroundStyle(Color.primary)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("seriesLock")
    }
}

extension View {
    /// For a control that changes the puzzle: while the puzzle can only be
    /// looked at it is dimmed, takes no taps, and VoiceOver calls it dimmed.
    func changesPuzzle(_ session: GridPuzzleSession) -> some View {
        disabled(session.lock != nil).opacity(session.lock == nil ? 1 : 0.4)
    }
}
