// Tests for what the grid takes its times from: which event moves it.

@testable import PencilMarks
import Testing

@MainActor
struct GridEventTests {
    private func shown(whole: Bool, choosing: Bool = false, labels: WholeGridLabels = .titles, titles: Bool = true) -> GridEvent.Shown {
        .init(isWhole: whole, isChoosing: choosing, shows: .init(labels: labels, sectionIcons: false, sectionTitles: titles))
    }

    @Test func everyChangeIsItsOwnEvent() {
        let whole = shown(whole: true), waiting = shown(whole: true, choosing: true), section = shown(whole: false)
        #expect(GridEvent(from: whole, to: waiting) == .zoomStarts)
        #expect(GridEvent(from: waiting, to: whole) == .zoomCanceled)
        #expect(GridEvent(from: waiting, to: section) == .intoSection)
        #expect(GridEvent(from: whole, to: section) == .zoomWithLargeText)
        #expect(GridEvent(from: section, to: whole) == .zoomOut)
        #expect(GridEvent(from: whole, to: shown(whole: true, labels: [.titles, .names])) == .wholeGridSwitches)
        #expect(GridEvent(from: section, to: shown(whole: false, titles: false)) == .sectionSwitches)
        #expect(GridEvent(from: whole, to: whole) == .nameAngles)
    }

    /// Drawing again without a change, as while the grid still shrinks, doesn't make it forget what it moves for.
    @Test func aChangeIsRememberedUntilTheNext() {
        let last = LastChange<Int>()
        #expect(last.leading(to: 1) == (1, 1))
        for _ in 0..<2 { #expect(last.leading(to: 2) == (1, 2)) }
        #expect(last.leading(to: 3) == (2, 3))
    }
}
