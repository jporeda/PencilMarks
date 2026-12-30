// Keeps a list where it is when it suddenly gets much shorter.

import SwiftUI

extension View {
    /// Leaves room under a list's rows when `change` makes it shorter, so what
    /// is above them stays under the finger instead of sliding down. The room
    /// is only what the place on screen needs, and goes as the person scrolls up.
    func keepsPlace(when change: some Equatable) -> some View { modifier(KeptPlace(change: change)) }
}

private struct KeptPlace<Change: Equatable>: ViewModifier {
    let change: Change

    /// The room under the last row, part of the list's content.
    @State private var room: CGFloat = 0
    /// Where the bottom of the screen is in the list's content, and how high that is.
    @State private var place = Place()
    /// Counts the changes, so only the last one ends the wait.
    @State private var changing: Int?

    private struct Place: Equatable {
        var bottom: CGFloat = 0
        var content: CGFloat = 0
        var screen: CGFloat = 0
    }

    func body(content: Content) -> some View {
        content
            .contentMargins(.bottom, room, for: .scrollContent)
            .onScrollGeometryChange(for: Place.self) { geometry in
                Place(bottom: geometry.contentOffset.y + geometry.containerSize.height - geometry.contentInsets.bottom,
                      content: geometry.contentSize.height, screen: geometry.containerSize.height)
            } action: { _, new in
                place = new
                if changing == nil { shrinkRoom() }
            }
            .onChange(of: change) {
                // As much as it could need, before the rows go.
                room = place.screen
                changing = (changing ?? 0) + 1
            }
            .task(id: changing) {
                guard changing != nil else { return }
                // Until the rows have gone.
                try? await Task.sleep(for: .seconds(Timing.Organize.listKeepsRoom))
                guard !Task.isCancelled else { return }
                changing = nil
                shrinkRoom()
            }
    }

    /// Leaves only the room without which the list would slide down now.
    private func shrinkRoom() {
        guard room > 0 else { return }
        let needed = max(0, place.bottom - (place.content - room)).rounded(.up)
        if needed < room { room = needed }
    }
}
