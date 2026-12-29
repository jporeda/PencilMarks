// A button that glides to a new place and size together with the grid.

import SwiftUI

/// Lays its button out anew at each moment of the movement, so that its words stay in the middle of it.
/// Taps count where it ends up, from the start.
struct MovingSlot<Content: View>: View, @MainActor Animatable {
    /// Where the button is now, and where it is at rest.
    var frame: CGRect
    let rest: CGRect
    var words: SmallWords?
    @ViewBuilder let content: (CGSize) -> Content

    init(_ frame: CGRect, words: SmallWords?, @ViewBuilder content: @escaping (CGSize) -> Content) {
        (self.frame, rest, self.words, self.content) = (frame, frame, words, content)
    }

    var animatableData: AnimatablePair<CGRect.AnimatableData, AnimatablePair<CGFloat, CGFloat>> {
        get { AnimatablePair(frame.animatableData, AnimatablePair(words?.size ?? 0, words?.narrowness ?? 0)) }
        set {
            frame.animatableData = newValue.first
            words?.size = newValue.second.first
            words?.narrowness = newValue.second.second
        }
    }

    var body: some View {
        content(frame.size)
            .environment(\.smallWords, words)
            .environment(\.restingPlace, frame == rest ? nil : rest.offsetBy(dx: -frame.minX, dy: -frame.minY))
            .frame(width: max(0, frame.width), height: max(0, frame.height))
            .offset(x: frame.minX, y: frame.minY)
            // It moves by its own numbers only.
            .transaction { $0.animation = nil }
    }
}

extension EnvironmentValues {
    /// Where a button that moves takes its taps, from its own top left. Nil at rest.
    @Entry var restingPlace: CGRect?
}

/// Takes taps in the button's place at rest.
struct RestingShape: Shape {
    let place: CGRect?

    func path(in rect: CGRect) -> Path { Path(place ?? rect) }
}
