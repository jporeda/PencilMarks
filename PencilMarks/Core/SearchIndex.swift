// The text search looks through, prepared once, and the search itself.
// Pure values: made and used away from the main thread, and both stop
// with `CancellationError` when their task is cancelled.

import Foundation

/// A copy of the library's text as it is stored, before it is decoded.
struct SearchSource: Sendable {
    /// One puzzle's notes, its encoded clues, statements and `GridDefinition`.
    struct StoredText: Sendable {
        var notes = ""
        var clues = Data()
        /// Nil when the puzzle has none.
        var statements: Data?
        var definition = Data()
    }

    var library: LibraryContents
    /// By puzzle id.
    var puzzleTexts: [UUID: StoredText] = [:]
    /// Each series' encoded `SeriesList`s, by series id.
    var seriesLists: [UUID: Data] = [:]
}

/// The library prepared for searching. It doesn't follow later changes; make a new one after a save.
struct SearchIndex: Sendable {
    /// A text with the form it is compared in.
    private struct Entry: Sendable {
        let text: String
        let folded: FoldedText

        init(_ text: String) {
            self.text = text
            folded = FoldedText(text)
        }
    }

    /// One place in a puzzle, in the order reasons are given.
    private struct Place: Sendable {
        let reason: SearchReason
        let entry: Entry
        /// "Clue 3" or "Statement 11", for one or a note on it.
        var name = ""
    }

    private struct IndexedPuzzle: Sendable {
        let puzzle: LibraryPuzzle
        let places: [Place]
    }

    let library: LibraryContents
    private let puzzles: [IndexedPuzzle]
    private let series: [(item: LibrarySeries, name: Entry, items: [Entry])]
    private let folders: [(item: LibraryFolder, name: Entry)]

    /// Decodes and prepares everything. Text that can't be read is left out;
    /// the puzzle or series is still found by the rest.
    init(_ source: SearchSource) throws {
        let library = source.library
        let decoder = JSONDecoder()
        let tags = Dictionary(uniqueKeysWithValues: Set(library.tags.map(\.id)).map { ($0, Entry(library.tag($0)?.title ?? "")) })
        self.library = library
        folders = library.folders.map { ($0, Entry($0.title)) }
        series = try library.series.map { item in
            try Task.checkCancellation()
            let lists = source.seriesLists[item.id].flatMap { try? decoder.decode([SeriesList].self, from: $0) } ?? []
            return (item, Entry(item.title), lists.flatMap(\.items).map(Entry.init))
        }
        puzzles = try library.puzzles.map { puzzle in
            try Task.checkCancellation()
            let text = source.puzzleTexts[puzzle.id] ?? .init()
            let clues = (try? Clue.list(clues: text.clues, statements: text.statements, decoder: decoder)) ?? []
            let names = (try? decoder.decode(GridDefinition.self, from: text.definition))?.categories.flatMap(\.items) ?? []
            var places = [Place(reason: .title, entry: Entry(puzzle.title))]
            places += library.tags(of: puzzle).compactMap { tag in tags[tag.id].map { Place(reason: .tag(tag.id), entry: $0) } }
            if !text.notes.isEmpty { places.append(Place(reason: .notes, entry: Entry(text.notes))) }
            places += clues.enumerated().filter { !$1.note.isEmpty }
                .map { Place(reason: .clueNote($1.id), entry: Entry($1.note), name: "\($1.kind.name) \($0 + 1)") }
            places += clues.enumerated().map { Place(reason: .clue($1.id), entry: Entry($1.text), name: "\($1.kind.name) \($0 + 1)") }
            places += names.map { Place(reason: .itemName, entry: Entry($0)) }
            return IndexedPuzzle(puzzle: puzzle, places: places)
        }
    }

    /// Finds what a query asks for, away from the main thread. Cancel the
    /// task to stop, and check `SearchResults.query` before showing them.
    @concurrent func results(for query: SearchQuery) async throws -> SearchResults { try find(query) }

    /// The same at once, on the caller's thread.
    func find(_ query: SearchQuery) throws -> SearchResults {
        try Task.checkCancellation()
        let tags = query.tagIDs.compactMap(library.tag)
        var results = SearchResults(query: query, tagTitles: tags.map(\.title))
        let words = SearchWords(query.text)
        guard !words.isEmpty || !tags.isEmpty else { return results }
        // Only puzzles have tags.
        if tags.isEmpty {
            if query.seriesID == nil { results.series = findSeries(words) }
            results.folders = findFolders(words, in: query.seriesID)
        }
        results.puzzles = try findPuzzles(words, tags: tags.map(\.id), in: query.seriesID)
        return results
    }

    // MARK: Puzzles

    private func findPuzzles(_ words: SearchWords, tags: [UUID], in seriesID: UUID?) throws -> [SearchResult] {
        var found: [(puzzle: LibraryPuzzle, place: Place?, second: Place?, isArchived: Bool, rank: Int)] = []
        for item in puzzles {
            try Task.checkCancellation()
            guard seriesID == nil || item.puzzle.seriesID == seriesID,
                  tags.allSatisfy(item.puzzle.filing.tagIDs.contains) else { continue }
            var place: Place?, second: Place?
            if !words.isEmpty {
                guard let best = Self.bestPlace(for: words, in: item.places) else { continue }
                place = best
                second = Self.secondPlace(after: best, for: words, in: item.places)
            }
            found.append((item.puzzle, place, second, library.isArchived(item.puzzle), place.map { Self.rank($0.reason) } ?? 0))
        }
        found.sort {
            if $0.isArchived != $1.isArchived { return $1.isArchived }
            if $0.rank != $1.rank { return $0.rank < $1.rank }
            return PuzzleSort.lastWorkedOn.isBefore($0.puzzle, $1.puzzle)
        }
        return found.map { puzzle, place, second, isArchived, _ in
            let names = [library.series(puzzle.seriesID)?.title, library.folder(of: puzzle)?.title]
            return SearchResult(id: puzzle.id, title: words.marked(puzzle.title), reason: place?.reason,
                                reasonLine: place.flatMap { Self.line(for: $0, words) },
                                secondLine: second.flatMap { Self.line(for: $0, words) },
                                place: Self.placeText(names, isArchived: isArchived),
                                isArchived: isArchived, seriesID: puzzle.seriesID)
        }
    }

    /// The first place that has every word. When the words are spread out,
    /// the first of those with the most words; nil when a word is nowhere.
    private static func bestPlace(for words: SearchWords, in places: [Place]) -> Place? {
        guard words.words.allSatisfy({ word in places.contains { $0.entry.folded.contains(word) } }) else { return nil }
        var best: (place: Place, count: Int)?
        for place in places {
            let count = words.count(in: place.entry.folded)
            if count == words.words.count { return place }
            if count > best?.count ?? 0 { best = (place, count) }
        }
        return best?.place
    }

    /// What else to say of a puzzle, if it has as many of the words: the clue
    /// beside a note, and a note beside the name or a tag. Many puzzles can
    /// share a clue, and the person's own note tells them apart.
    private static func secondPlace(after best: Place, for words: SearchWords, in places: [Place]) -> Place? {
        let wantsClue = best.reason.isNote
        guard wantsClue || best.reason.isNameOrTag else { return nil }
        let others = places.filter { wantsClue ? $0.reason.isClue : $0.reason.isNote }
        let count = words.count(in: best.entry.folded)
        return others.first { words.count(in: $0.entry.folded) >= count }
    }

    /// The order of the list: names, tags and the person's notes, then the puzzles' own clues and names.
    private static func rank(_ reason: SearchReason) -> Int {
        switch reason {
        case .title: 0
        case .tag: 1
        case .notes: 2
        case .clueNote: 3
        case .clue: 4
        case .itemName: 5
        }
    }

    private static func line(for place: Place, _ words: SearchWords) -> MarkedText? {
        let text = place.entry.text
        return switch place.reason {
        case .title: nil
        case .tag: MarkedText(plain: "Tagged ") + words.marked(text)
        case .clue: MarkedText(plain: "\(place.name): ") + words.snippet(of: text)
        case .notes: MarkedText(plain: "Note: “") + words.snippet(of: text) + MarkedText(plain: "”")
        case .clueNote: MarkedText(plain: "Note on \(place.name.lowercased()): “") + words.snippet(of: text) + MarkedText(plain: "”")
        case .itemName: MarkedText(plain: "Has the name ") + words.marked(text)
        }
    }

    // MARK: Series and folders

    private func findSeries(_ words: SearchWords) -> [SearchResult] {
        var found: [(result: SearchResult, isByName: Bool)] = []
        for (item, name, items) in series {
            let isByName = words.count(in: name.folded) == words.words.count
            // Several words may be the series' name and one of its items.
            guard words.words.allSatisfy({ word in name.folded.contains(word) || items.contains { $0.folded.contains(word) } })
            else { continue }
            let entry = isByName ? nil : items.max { words.count(in: $0.folded) < words.count(in: $1.folded) }
            found.append((SearchResult(id: item.id, title: words.marked(item.title),
                                       reasonLine: entry.map { MarkedText(plain: "Has the name ") + words.marked($0.text) },
                                       place: Self.placeText([], isArchived: item.archivedAt != nil),
                                       isArchived: item.archivedAt != nil), isByName))
        }
        return Self.ordered(found)
    }

    private func findFolders(_ words: SearchWords, in seriesID: UUID?) -> [SearchResult] {
        let found = folders.filter { folder in
            (seriesID == nil || folder.item.seriesID == seriesID)
                && words.count(in: folder.name.folded) == words.words.count
        }
        return Self.ordered(found.map { folder in
            let isArchived = library.isArchived(folder.item)
            let place = Self.placeText([library.series(folder.item.seriesID)?.title], isArchived: isArchived)
            return (SearchResult(id: folder.item.id, title: words.marked(folder.item.title), place: place,
                                 isArchived: isArchived, seriesID: folder.item.seriesID), true)
        })
    }

    /// Archived ones last, then those found by their own name first, then by name.
    private static func ordered(_ found: [(result: SearchResult, isByName: Bool)]) -> [SearchResult] {
        found.sorted {
            if $0.result.isArchived != $1.result.isArchived { return $1.result.isArchived }
            if $0.isByName != $1.isByName { return $0.isByName }
            return NameOrder.isBefore(($0.result.title.text, $0.result.id), ($1.result.title.text, $1.result.id))
        }.map(\.result)
    }

    private static func placeText(_ names: [String?], isArchived: Bool) -> String? {
        let place = names.compactMap { $0 }.joined(separator: ", ")
        let parts = [place, isArchived ? "Archived" : ""].filter { !$0.isEmpty }
        return parts.isEmpty ? nil : parts.joined(separator: ". ")
    }
}

private extension SearchReason {
    var isNameOrTag: Bool {
        switch self {
        case .title, .tag: true
        case .notes, .clueNote, .clue, .itemName: false
        }
    }

    var isNote: Bool {
        switch self {
        case .notes, .clueNote: true
        case .title, .tag, .clue, .itemName: false
        }
    }

    var isClue: Bool { if case .clue = self { true } else { false } }
}
