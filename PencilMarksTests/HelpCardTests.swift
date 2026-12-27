// Tests for what the Help page's card says at each step, and for when the
// page shows that it is waiting.

import Foundation
import Testing
@testable import PencilMarks

struct HelpCardTests {
    private static let square = CellAddress(ItemRef(category: 0, item: 0), ItemRef(category: 1, item: 0))
    private static let hint = GridHint(
        step1: "Look at People and Cakes.", step2: "In Cy's row, only one square is blank.",
        step3: "Cy and Lemon: match", section: GridBlock(rowCategory: 0, columnCategory: 1),
        squares: [square], mark: .yes, clueID: nil)

    private func check(_ verdict: CheckResult.Verdict, wrongMatches: Int = 0, misfit: ClueMisfit? = nil,
                       note: String? = nil) -> HelpCardSubject {
        .check(CheckResult(verdict: verdict, headline: "Headline", detail: verdict == .notSolved ? "Still here." : nil,
                           sectionLine: "It's in Cakes and Things.", wrong: [Self.square],
                           wrongMatches: Array(repeating: Self.square, count: wrongMatches),
                           misfit: misfit, addedCluesNote: note))
    }

    @Test func aHintTellsOneStepAtATime() {
        let steps = (1...3).map { HelpCardContent(.hint(Self.hint), step: $0) }
        #expect(steps[0].lines == ["1. Look at People and Cakes."])
        #expect(steps[1].lines.last == "2. In Cy's row, only one square is blank.")
        #expect(steps[1].buttons[0].title == "Show Me the Mark")
        #expect(steps[1].buttons[0].caption == "This doesn't mark it for you.")
        #expect(steps[2].lines.count == 3)
        #expect(steps[2].buttons.map(\.title) == ["Mark It for Me", "I'll Do It"])
        #expect(!steps[1].buttons.contains { $0.action == .useHint }, "nothing is marked before step 3")
    }

    @Test func aWrongMarkIsShownOnlyAfterItsSection() {
        let first = HelpCardContent(check(.someWrong), step: 1)
        #expect(first.lines == ["Nothing has been changed."])
        #expect(first.buttons.map(\.title) == ["Which Section?", "I'll Look for It"])
        #expect(first.buttons[0].action == .nextStep)
        let second = HelpCardContent(check(.someWrong), step: 2)
        #expect(second.lines == ["It's in Cakes and Things."])
        #expect(second.buttons[0].title == "Show the Mark")
        #expect(second.buttons[0].caption == "This may give away a match.")
        #expect(second.buttons[0].action == .showWrongMark)
    }

    @Test func aFullWrongGridOffersOnlyToShow() {
        let id = UUID()
        let subject = check(.notSolved, wrongMatches: 6, misfit: ClueMisfit(clueID: id, text: "Clue 10 doesn't fit."))
        let content = HelpCardContent(subject, step: 1)
        #expect(content.boldLine == "Still here.")
        #expect(content.lines == ["Clue 10 doesn't fit."])
        #expect(content.clueID == id)
        #expect(content.buttons.map(\.title) == ["Show the 6 Wrong Matches", "I'll Look for It"])
        #expect(content.buttons[0].caption == "One slip can make several matches wrong.")
        #expect(HelpCardContent(check(.notSolved, wrongMatches: 6), step: 1).lines.isEmpty, "no clue to name")
    }

    @Test func addedCluesAreMentionedWithEveryResult() {
        for verdict in [CheckResult.Verdict.allFit, .someWrong, .notSolved] {
            #expect(HelpCardContent(check(verdict, note: "Clues you added aren't checked."), step: 1)
                .lines.last == "Clues you added aren't checked.")
        }
    }

    @Test func onlyResultsWithSomethingToReadGetACard() {
        #expect(HelpCardSubject(CheckState.none) == nil)
        #expect(HelpCardSubject(CheckState.checking) == nil)
        guard case let .check(solved) = check(.solved), case let .check(wrong) = check(.someWrong) else { return }
        #expect(HelpCardSubject(CheckState.done(solved)) == nil, "a solved puzzle has its own screen")
        #expect(HelpCardSubject(CheckState.done(wrong)) == .check(wrong))
        #expect(HelpCardSubject(HintState.none, check: .none) == nil)
        #expect(HelpCardSubject(HintState.none, check: .failed) == .message(CheckState.failedText))
        #expect(HelpCardSubject(HintState.wrongMarks(wrong), check: .none) == .check(wrong))
        let disagree = HelpCardContent(.disagree([Self.square, Self.square]), step: 1)
        #expect(disagree.heading == "Two of your marks disagree.")
        #expect(disagree.buttons[0].title == "Show Them")
        #expect(disagree.buttons[0].action == .show([Self.square, Self.square]))
    }
}

@MainActor
struct HelpRequestTests {
    /// Work that ends when the test says so.
    private final class Gate {
        private var waiting: CheckedContinuation<Void, Never>?
        private(set) var isOpen = false
        func wait() async {
            if !isOpen { await withCheckedContinuation { waiting = $0 } }
        }
        func open() {
            isOpen = true
            waiting?.resume()
            waiting = nil
        }
    }

    private func wait(for condition: () -> Bool) async throws {
        for _ in 0..<400 where !condition() { try await Task.sleep(for: .milliseconds(5)) }
        #expect(condition())
    }

    @Test func quickWorkNeverShowsWaiting() async throws {
        let request = HelpRequest(waitingAfter: .seconds(60), slowAfter: .seconds(120))
        var finished = 0
        request.start(.check, work: {}, finish: { finished += 1 })
        #expect(request.kind == .check)
        #expect(request.phase == .quick)
        try await wait { finished == 1 }
        #expect(request.kind == nil)
    }

    @Test func longWorkShowsWaitingThenSlow() async throws {
        let request = HelpRequest(waitingAfter: .milliseconds(1), slowAfter: .milliseconds(200))
        let gate = Gate()
        var finished = false
        request.start(.hint, work: { await gate.wait() }, finish: { finished = true })
        try await wait { request.phase == .waiting }
        try await wait { request.phase == .slow }
        #expect(!finished)
        gate.open()
        try await wait { finished }
        #expect(request.kind == nil)
        #expect(request.phase == .quick)
    }

    @Test func aCancelledResultIsDroppedAndTheNextOneIsNot() async throws {
        let request = HelpRequest(waitingAfter: .seconds(60), slowAfter: .seconds(120))
        let gate = Gate()
        var results: [String] = []
        request.start(.check, work: { await gate.wait() }, finish: { results.append("first") })
        request.start(.hint, work: {}, finish: { results.append("ignored") })
        #expect(request.kind == .check, "one at a time")
        #expect(request.cancel())
        #expect(!request.cancel(), "nothing left to cancel")
        request.start(.check, work: {}, finish: { results.append("second") })
        gate.open()
        try await wait { !results.isEmpty && request.kind == nil }
        try await Task.sleep(for: .milliseconds(20))
        #expect(results == ["second"])
    }
}
