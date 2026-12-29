// How views around the grid go along with its movement.

import SwiftUI

/// Moves and resizes a view together with the grid when a value changes. With Reduce Motion it fades in at its new place.
struct MovesWithGrid<Value: Equatable & SendableMetatype>: ViewModifier {
    let value: Value
    /// Where it comes to be, if that is known: with Reduce Motion it stays as it is when this does.
    var place: CGRect?
    @Environment(\.accessibilityReduceMotion) private var reducesMotion
    @Environment(\.followsFinger) private var followsFinger
    /// How often it has faded in at a new place.
    @State private var fades = 0

    private struct Change: Equatable {
        var value: Value?
        var place: CGRect?
    }

    @ViewBuilder
    func body(content: Content) -> some View {
        if reducesMotion {
            content.keyframeAnimator(initialValue: 1.0, trigger: fades) { content, share in content.opacity(share) } keyframes: { _ in
                MoveKeyframe(0)
                LinearKeyframe(1, duration: 0.2)
            }
            .onChange(of: Change(value: place == nil ? value : nil, place: place)) { if !followsFinger { fades += 1 } }
        } else {
            content.animation(followsFinger ? nil : GridMoment.moving, value: value)
        }
    }
}

/// Fades a view in and out where it is, for as long as the grid moves. What fades out takes no taps, so that they
/// count for what is there in the end. What fades in takes them from the start, for which it can't be quite clear.
struct FadesWithGrid: Transition {
    func body(content: Content, phase: TransitionPhase) -> some View {
        content.opacity(phase == .identity ? 1 : phase == .willAppear ? 0.01 : 0).allowsHitTesting(phase != .didDisappear)
    }
}

extension View {
    /// For what lies over the grid at its final place, right after a tap that asks for it. Over a grid that stays as it is it
    /// shows at once; one that shrinks first is nearly there when it comes. It goes before the grid leaves.
    func fadesOverGrid(shrinks: Bool) -> some View {
        let coming = shrinks ? Animation.easeOut(duration: 0.08).delay(GridMoment.shrinking * 0.5) : .easeOut(duration: 0.04)
        return transition(AnyTransition.asymmetric(insertion: AnyTransition(FadesWithGrid()).animation(coming),
                                            removal: AnyTransition(FadesWithGrid()).animation(.easeOut(duration: 0.08))))
    }

    /// What goes is nearly gone before what comes shows, so that the two are hardly over each other.
    /// What lies over the grid itself leaves sooner, before the grid is far on its way.
    func fadesWithGrid(leavesSooner: Bool = false) -> some View {
        transition(AnyTransition.asymmetric(
            insertion: AnyTransition(FadesWithGrid()).animation(.easeOut(duration: GridMoment.duration * 0.6).delay(GridMoment.duration * 0.4)),
            removal: AnyTransition(FadesWithGrid()).animation(.easeOut(duration: leavesSooner ? 0.08 : GridMoment.duration * 0.5))))
    }
}
