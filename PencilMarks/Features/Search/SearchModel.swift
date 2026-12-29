// Runs the searches of the Search page away from typing: waits for a pause,
// drops what comes too late, and says when a search takes long.

import Foundation
import Observation

/// The state of one Search page. All reading and searching is off the main thread.
@MainActor
@Observable
final class SearchModel {
    /// How long to wait; tests use other times.
    struct Pace {
        /// After the last letter.
        var typing: Duration = .seconds(Timing.Search.typingPause)
        /// Until a search shows that it is running.
        var slow: Duration = .seconds(Timing.Search.searchingShows)
    }

    /// What was found last. Kept, and faded by the page, while a new search runs.
    private(set) var shown: SearchResults?
    /// The search running now has taken longer than a moment.
    private(set) var isSlow = false
    /// Why the library couldn't be read.
    private(set) var problem: String?
    /// True while a finger is on the results, which then don't change under it.
    @ObservationIgnored var isHeld = false {
        didSet { if !isHeld, let held { show(held) } }
    }

    @ObservationIgnored private(set) var query = SearchQuery()
    /// Results that came while a finger was on the list.
    @ObservationIgnored private var held: SearchResults?
    @ObservationIgnored private var indexing: Task<SearchIndex, Error>?
    /// The newest search, for tests to wait for.
    @ObservationIgnored private(set) var searching: Task<Void, Never>?
    @ObservationIgnored private let pace: Pace
    @ObservationIgnored private let makeIndex: @MainActor () async throws -> SearchIndex
    /// Speaks to a person using VoiceOver.
    @ObservationIgnored private let say: (String) -> Void

    init(pace: Pace = Pace(), say: @escaping (String) -> Void = { _ in },
         makeIndex: @escaping @MainActor () async throws -> SearchIndex) {
        self.pace = pace
        self.say = say
        self.makeIndex = makeIndex
    }

    /// Looks for something else. `isTyping` waits for a pause first.
    func ask(_ query: SearchQuery, isTyping: Bool = false) {
        guard query != self.query else { return }
        self.query = query
        search(after: isTyping ? pace.typing : .zero)
    }

    /// Reads the library again, because it changed or may have, and repeats the search.
    func refresh() {
        indexing?.cancel()
        let makeIndex = makeIndex
        indexing = Task { try await makeIndex() }
        search(after: .zero)
    }

    /// Stops all work, when the page is left.
    func stop() {
        searching?.cancel()
        indexing?.cancel()
        indexing = nil
    }

    private func search(after pause: Duration) {
        searching?.cancel()
        held = nil
        let query = query
        guard !query.isEmpty else {
            shown = nil
            isSlow = false
            return
        }
        searching = Task {
            if pause > .zero { try? await Task.sleep(for: pause) }
            guard !Task.isCancelled else { return }
            let slow = Task {
                try? await Task.sleep(for: pace.slow)
                guard !Task.isCancelled, !isSlow else { return }
                isSlow = true
                say("Searching")
            }
            defer { slow.cancel() }
            do {
                if indexing == nil {
                    let makeIndex = makeIndex
                    indexing = Task { try await makeIndex() }
                }
                guard let index = try await indexing?.value else { return }
                let results = try await index.results(for: query)
                guard !Task.isCancelled, results.query == self.query else { return }
                isSlow = false
                problem = nil
                if isHeld { held = results } else { show(results) }
            } catch {
                // Cancelled means a newer search has taken over.
                guard !Task.isCancelled, !(error is CancellationError) else { return }
                isSlow = false
                indexing = nil
                problem = error.localizedDescription
            }
        }
    }

    private func show(_ results: SearchResults) {
        held = nil
        // Coming back to the page finds the same again, and leaves the list as it is.
        guard results != shown else { return }
        let isNew = results.query != shown?.query
        shown = results
        if isNew { say(results.spokenCount) }
    }
}

extension SearchResults {
    /// "1 series and 9 puzzles found", or "Nothing for “lantrn”".
    var spokenCount: String {
        isEmpty ? nothingFound
            : OrganizeWording.list(OrganizeWording.parts(series: series.count, folders: folders.count, puzzles: puzzles.count)) + " found"
    }
}

/// What the Search page keeps when iOS closes the app: the words, tags and ticks.
struct SearchMemory: Codable, Hashable {
    /// The key it is kept under for the window.
    static let key = "search"

    var seriesID: UUID?
    var text = ""
    var tagIDs: Set<UUID> = []
    var showsAll = false
    var isSelecting = false
    var selected: Set<UUID> = []

    var query: SearchQuery {
        SearchQuery(text: text, tagIDs: tagIDs.sorted { $0.uuidString < $1.uuidString }, seriesID: seriesID)
    }
}
