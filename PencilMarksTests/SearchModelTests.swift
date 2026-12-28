// How the Search page runs its searches: only the newest one counts, a slow
// one says so, and results never change under a finger.

import Foundation
import Testing
@testable import PencilMarks

@MainActor
struct SearchModelTests {
    /// Long enough for any search here, on a busy computer too.
    private func wait(_ what: String, until isDone: () -> Bool) async {
        for _ in 0..<500 where !isDone() { try? await Task.sleep(for: .milliseconds(10)) }
        #expect(isDone(), "\(what) never happened")
    }

    /// `slow` is longer than the whole run of tests can take on a busy computer.
    private func model(_ library: OrganizedLibrary, slow: Duration = .seconds(3600), say: @escaping (String) -> Void = { _ in }) -> SearchModel {
        SearchModel(pace: .init(typing: .milliseconds(1), slow: slow), say: say) { try await library.store.searchIndex() }
    }

    @Test func itFindsWhatWasAskedAndSaysHowMany() async throws {
        let library = try OrganizedLibrary()
        var spoken: [String] = []
        let model = model(library) { spoken.append($0) }
        model.refresh()
        #expect(model.shown == nil, "nothing was asked yet")
        model.ask(SearchQuery(text: "manor 3"), isTyping: true)
        await wait("a result") { model.shown != nil }
        #expect(model.shown?.puzzles.map(\.title.text) == ["Manor 3"])
        #expect(spoken == ["1 puzzle found"])
        model.ask(SearchQuery())
        #expect(model.shown == nil, "clearing the words takes the results away at once")
    }

    @Test func onlyTheNewestWordsCount() async throws {
        let library = try OrganizedLibrary()
        let model = model(library)
        for text in ["m", "ma", "manor 1", "manor 2"] { model.ask(SearchQuery(text: text), isTyping: true) }
        await wait("a result") { model.shown != nil }
        #expect(model.shown?.query.text == "manor 2")
        try await Task.sleep(for: .milliseconds(100))
        #expect(model.shown?.query.text == "manor 2", "no older search arrives later")
    }

    @Test func resultsWaitWhileAFingerIsOnTheList() async throws {
        let library = try OrganizedLibrary()
        let model = model(library)
        model.ask(SearchQuery(text: "manor 1"))
        await wait("the first result") { model.shown != nil }
        model.isHeld = true
        model.ask(SearchQuery(text: "manor 2"))
        try await Task.sleep(for: .milliseconds(300))
        #expect(model.shown?.query.text == "manor 1")
        model.isHeld = false
        await wait("the second result") { model.shown?.query.text == "manor 2" }
    }

    @Test func aSlowSearchSaysSoAndKeepsTheOldResults() async throws {
        let library = try OrganizedLibrary()
        var gate: CheckedContinuation<Void, Never>?
        var isSlow = false
        var spoken: [String] = []
        let model = SearchModel(pace: .init(typing: .zero, slow: .milliseconds(20)), say: { spoken.append($0) }) {
            if isSlow { await withCheckedContinuation { gate = $0 } }
            return try await library.store.searchIndex()
        }
        model.ask(SearchQuery(text: "manor 1"))
        await wait("the first result") { model.shown != nil }
        isSlow = true
        spoken = []
        model.refresh()
        model.ask(SearchQuery(text: "manor 2"))
        await wait("the sign of a slow search") { model.isSlow && gate != nil }
        #expect(model.shown?.query.text == "manor 1", "the old results stay to be tapped")
        #expect(spoken == ["Searching"])
        gate?.resume()
        await wait("the second result") { model.shown?.query.text == "manor 2" }
        #expect(!model.isSlow)
        #expect(spoken == ["Searching", "1 puzzle found"])
    }

    @Test func refreshingShowsWhatChangedAndSaysNothing() async throws {
        let library = try OrganizedLibrary()
        var spoken: [String] = []
        let model = model(library) { spoken.append($0) }
        model.ask(SearchQuery(text: "manor 1"))
        await wait("a result") { model.shown != nil }
        try library.store.archive(.init(puzzles: library.ids(1)))
        model.refresh()
        await wait("the changed row") { model.shown?.puzzles.first?.isArchived == true }
        #expect(spoken == ["1 puzzle found"])
    }

    @Test func aFailureIsShownAndTheNextSearchTriesAgain() async throws {
        let library = try OrganizedLibrary()
        var fails = true
        let model = SearchModel(pace: .init(typing: .zero, slow: .seconds(3600))) {
            if fails { throw OrganizeProblem.changedSince }
            return try await library.store.searchIndex()
        }
        model.ask(SearchQuery(text: "manor 1"))
        await wait("the problem") { model.problem != nil }
        fails = false
        model.ask(SearchQuery(text: "manor 2"))
        await wait("a result") { model.shown != nil }
        #expect(model.problem == nil)
    }

    @Test func whatWasDeletedIsLeftOut() async throws {
        let library = try OrganizedLibrary()
        let results = try await library.store.searchIndex().results(for: SearchQuery(text: "manor"))
        try library.store.deleteForever(.init(puzzles: library.ids(1)))
        #expect(results.without(goneFrom: try library.saved()).puzzles.count == results.puzzles.count - 1)
        try library.store.deleteForever(.init(series: [library.manor.id]))
        #expect(results.without(goneFrom: try library.saved()).isEmpty)
    }

    @Test func aResultOpensWhereItWasFound() {
        let id = UUID(), clue = UUID()
        func place(_ reason: SearchReason?) -> OrganizePlace {
            SearchResult(id: id, title: MarkedText(plain: "x"), reason: reason, place: nil, isArchived: false).puzzlePlace
        }
        #expect(place(.clue(clue)) == .puzzle(id, clue: clue, notes: false))
        #expect(place(.clueNote(clue)) == .puzzle(id, clue: clue, notes: false))
        #expect(place(.notes) == .puzzle(id, clue: nil, notes: true))
        #expect(place(.title) == .puzzle(id, clue: nil, notes: false))
        #expect(place(nil) == .puzzle(id, clue: nil, notes: false))
    }
}
