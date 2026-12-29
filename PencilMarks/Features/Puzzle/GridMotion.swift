// What the grid moves for, and how views around it go along with it. The times are in `Timing`.

import SwiftUI

/// What the person did that moves the grid. Each has its own times.
enum GridEvent: CaseIterable {
    case wholeGridSwitches, sectionSwitches, nameAngles
    case zoomStarts, zoomCanceled, intoSection, zoomWithLargeText, zoomOut

    /// What the grid shows before and after.
    struct Shown: Hashable {
        var isWhole: Bool
        /// Zoom waits for a section.
        var isChoosing: Bool
        var shows: GridStage.Shows
    }

    init(from old: Shown, to new: Shown) {
        self = if old.isWhole != new.isWhole {
            new.isWhole ? .zoomOut : old.isChoosing ? .intoSection : .zoomWithLargeText
        } else if old.isChoosing != new.isChoosing {
            new.isChoosing ? .zoomStarts : .zoomCanceled
        } else if old.shows != new.shows {
            new.isWhole ? .wholeGridSwitches : .sectionSwitches
        } else {
            .nameAngles
        }
    }

    /// How the grid itself moves. Only the shrinking that a tap on Zoom waits for starts fast.
    var moves: Animation {
        switch self {
        case .wholeGridSwitches: .easeInOut(duration: Timing.WholeGridSwitches.gridMoves)
        case .sectionSwitches: .easeInOut(duration: Timing.SectionSwitches.gridMoves)
        case .nameAngles: .easeInOut(duration: Timing.AnglesOfNames.gridMoves)
        case .zoomStarts: .easeOut(duration: Timing.ZoomStarts.gridShrinks)
        case .zoomCanceled: .easeInOut(duration: Timing.ZoomCanceled.gridGrowsBack)
        case .intoSection: .easeInOut(duration: Timing.ZoomIntoSection.gridMoves)
        case .zoomWithLargeText: .easeInOut(duration: Timing.ZoomWithLargeText.gridMoves)
        case .zoomOut: .easeInOut(duration: Timing.ZoomOut.gridMoves)
        }
    }

    /// The fade that takes its place with Reduce Motion. Angles change at once there.
    var fadesInstead: Animation? {
        switch self {
        case .wholeGridSwitches: .easeInOut(duration: Timing.WholeGridSwitches.gridFadesInstead)
        case .sectionSwitches: .easeInOut(duration: Timing.SectionSwitches.gridFadesInstead)
        case .nameAngles: nil
        case .zoomStarts: .easeInOut(duration: Timing.ZoomStarts.gridFadesInstead)
        case .zoomCanceled: .easeInOut(duration: Timing.ZoomCanceled.gridFadesInstead)
        case .intoSection: .easeInOut(duration: Timing.ZoomIntoSection.gridFadesInstead)
        case .zoomWithLargeText: .easeInOut(duration: Timing.ZoomWithLargeText.gridFadesInstead)
        case .zoomOut: .easeInOut(duration: Timing.ZoomOut.gridFadesInstead)
        }
    }
}

/// Remembers what a value was before it last changed, since how a change is animated depends on both.
@MainActor
final class LastChange<Value: Equatable> {
    private var old: Value?
    private var new: Value?

    /// The change that led to a value. Asking again for the same value gives the same change.
    func leading(to value: Value) -> (old: Value, new: Value) {
        if new != value { (old, new) = (new, value) }
        return (old ?? value, value)
    }
}

/// How long a view takes to move with the grid, and to fade in at its new place with Reduce Motion.
struct MoveTimes {
    var moves: Double
    var fadesInstead: Double
}

/// Moves and resizes a view together with the grid when a value changes. With Reduce Motion it fades in at its new place.
struct MovesWithGrid<Value: Equatable & SendableMetatype>: ViewModifier {
    let value: Value
    /// Where it comes to be, if that is known: with Reduce Motion it stays as it is when this does.
    var place: CGRect?
    /// The times for a change from one value to another.
    let times: (_ old: Value, _ new: Value) -> MoveTimes
    @Environment(\.accessibilityReduceMotion) private var reducesMotion
    @Environment(\.followsFinger) private var followsFinger
    @State private var last = LastChange<Value>()
    /// How often it has faded in at a new place, and how long that takes.
    @State private var fades = 0
    @State private var fadeTime = 0.0

    private struct Change: Equatable {
        var value: Value
        var place: CGRect?
    }

    @ViewBuilder
    func body(content: Content) -> some View {
        if reducesMotion {
            let fadeTime = fadeTime
            content.keyframeAnimator(initialValue: 1.0, trigger: fades) { content, share in content.opacity(share) } keyframes: { _ in
                MoveKeyframe(0)
                LinearKeyframe(1, duration: fadeTime)
            }
            .onChange(of: Change(value: value, place: place)) { old, new in
                guard !followsFinger, new.place == nil ? old.value != new.value : old.place != new.place else { return }
                self.fadeTime = times(old.value, new.value).fadesInstead
                fades += 1
            }
        } else {
            let change = last.leading(to: value)
            content.animation(followsFinger ? nil : .easeInOut(duration: times(change.old, change.new).moves), value: value)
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

/// How long a view waits before it fades in, and how long that takes.
struct FadeIn: Equatable {
    var waits = 0.0
    var takes: Double

    /// What makes one section's parts come.
    enum SectionComes {
        case chosen, withLargeText, afterNotes

        var bar: FadeIn {
            switch self {
            case .chosen: FadeIn(waits: Timing.ZoomIntoSection.barWaits, takes: Timing.ZoomIntoSection.barFades)
            case .withLargeText: FadeIn(waits: Timing.ZoomWithLargeText.barWaits, takes: Timing.ZoomWithLargeText.barFades)
            case .afterNotes: FadeIn(waits: Timing.NotesTyped.barWaits, takes: Timing.NotesTyped.barFades)
            }
        }

        /// The squares draw nothing themselves, so this is the Names button.
        var squares: FadeIn {
            switch self {
            case .chosen: FadeIn(waits: Timing.ZoomIntoSection.namesButtonWaits, takes: Timing.ZoomIntoSection.namesButtonFades)
            case .withLargeText: FadeIn(waits: Timing.ZoomWithLargeText.squaresWait, takes: Timing.ZoomWithLargeText.squaresFade)
            case .afterNotes: FadeIn(waits: Timing.NotesTyped.namesButtonWaits, takes: Timing.NotesTyped.namesButtonFades)
            }
        }

        var controls: FadeIn {
            switch self {
            case .chosen: FadeIn(waits: Timing.ZoomIntoSection.controlsWait, takes: Timing.ZoomIntoSection.controlsFade)
            case .withLargeText: FadeIn(waits: Timing.ZoomWithLargeText.controlsWait, takes: Timing.ZoomWithLargeText.controlsFade)
            case .afterNotes: FadeIn(waits: Timing.NotesTyped.controlsWait, takes: Timing.NotesTyped.controlsFade)
            }
        }
    }

    /// What makes the whole grid's buttons come.
    enum WholeGridComes {
        case zoomedOut, afterNotes

        var buttons: FadeIn {
            switch self {
            case .zoomedOut: FadeIn(waits: Timing.ZoomOut.wholeGridWaits, takes: Timing.ZoomOut.wholeGridFades)
            case .afterNotes: FadeIn(waits: Timing.NotesTyped.wholeGridWaits, takes: Timing.NotesTyped.wholeGridFades)
            }
        }
    }

    /// The sections that light up after a tap on Zoom. A grid that slides shrinks first.
    static func sections(shrinks: Bool) -> FadeIn {
        shrinks ? FadeIn(waits: Timing.ZoomStarts.sectionsWaitForGrid, takes: Timing.ZoomStarts.sectionsLightUpAfterWait)
            : FadeIn(takes: Timing.ZoomStarts.sectionsLightUp)
    }
}

extension View {
    /// Fades in and out while the grid moves. How it goes is decided before it does: SwiftUI removes a view as it last was.
    func fadesWithGrid(comes: FadeIn, goes: Double) -> some View {
        transition(AnyTransition.asymmetric(
            insertion: AnyTransition(FadesWithGrid()).animation(.easeOut(duration: comes.takes).delay(comes.waits)),
            removal: AnyTransition(FadesWithGrid()).animation(.easeOut(duration: goes))))
    }
}
