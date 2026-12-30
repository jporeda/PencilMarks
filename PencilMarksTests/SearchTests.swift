// Tests how search compares and marks text, what it finds and in what
// order, and that the store's text reaches it.

import Foundation
import SwiftData
import Testing
@testable import PencilMarks

struct SearchTextTests {
    @Test(arguments: [
        ("lantern", "The Lantern", ["Lantern"]), ("ZOE", "Zoë's café", ["Zoë"]), ("café", "CAFE", ["CAFE"]),
        ("ant", "Lantern, ant", ["ant", "ant"]), ("cy lan", "Cy, Lantern", ["Cy", "Lan"]), ("ann nn", "Anna", ["Ann"]),
        ("cy's", "Cy’s hat", ["Cy’s"]), ("strasse", "Hall", []), ("🎩", "A 🎩 hat", ["🎩"]), ("", "Hall", [])
    ])
    func marks(words: String, text: String, found: [String]) {
        let marked = SearchWords(words).marked(text)
        #expect(marked.found == found && marked.text == text)
    }

    @Test func aLongTextShowsThePartAroundTheMatch() {
        let start = String(repeating: "one two ", count: 40), end = String(repeating: "six ten ", count: 40)
        let snippet = SearchWords("lantern").snippet(of: start + "the Lantern\nglows " + end)
        #expect(snippet.found == ["Lantern"] && snippet.text.contains("the Lantern glows six"))
        #expect(snippet.text.hasPrefix("…") && snippet.text.hasSuffix("…") && snippet.text.count <= 112)
        #expect(["…one ", "…two "].contains(snippet.text.prefix(5)), "it starts with a whole word")
        #expect(SearchWords("lantern").snippet(of: "A Lantern").text == "A Lantern")
        let word = String(repeating: "x", count: 300)
        #expect(SearchWords(word).snippet(of: word + word).found == [word + word])
        #expect(SearchWords("glows").snippet(of: start + "it glows").text.hasSuffix("it glows"), "a match at the end")
    }
}

struct SearchIndexTests {
    private static let manor = LibrarySeries(id: UUID(), title: "Manor")
    private static let farm = LibrarySeries(id: UUID(), title: "Farm", archivedAt: Date(timeIntervalSince1970: 9))
    private static let two = LibraryFolder(id: UUID(), seriesID: manor.id, title: "Chapter Two", position: 0)
    private static let night = LibraryFolder(id: UUID(), seriesID: farm.id, title: "Lantern Nights", position: 0)
    private static let hard = LibraryTag(id: UUID(), title: "Hard")
    private static let clue = Clue(text: "Cy did not carry the Lantern.")
    private static let noted = Clue(text: "Ada was late.", note: "or the lantern?")

    private static func puzzle(_ title: String, worked: Double = 0, in series: LibrarySeries? = nil, folder: LibraryFolder? = nil,
                               tags: [LibraryTag] = [], archived: Bool = false) -> LibraryPuzzle {
        LibraryPuzzle(id: UUID(), title: title, updatedAt: Date(timeIntervalSince1970: worked), seriesID: series?.id,
                      filing: .init(folderID: folder?.id, tagIDs: tags.map(\.id), archivedAt: archived ? Date(timeIntervalSince1970: 1) : nil))
    }

    private static let byName = puzzle("Lantern Light", worked: 1, in: manor)
    private static let byClue = puzzle("Manor 14", worked: 2, in: manor, folder: two, tags: [hard])
    private static let byLateClue = puzzle("Manor 15", worked: 3, in: manor)
    private static let byNote = puzzle("Alone", worked: 9)
    private static let byClueNote = puzzle("Late", worked: 9)
    private static let byItem = puzzle("Shed", worked: 9)
    private static let away = puzzle("Lantern Shed", worked: 99, in: manor, archived: true)
    private static let other = puzzle("Nothing here", worked: 99, tags: [hard])

    private static func index() throws -> SearchIndex {
        let encoder = JSONEncoder()
        func clues(_ clues: Clue...) throws -> SearchSource.StoredText { .init(clues: try encoder.encode(clues)) }
        let names = GridDefinition(categories: [PuzzleCategory(name: "Things", items: ["Key", "Lanterna"])])
        var item = try clues(clue)
        item.clues = Data("damaged".utf8)
        item.definition = try encoder.encode(names)
        return try SearchIndex(SearchSource(
            library: LibraryContents(series: [manor, farm], folders: [two, night],
                                     puzzles: [other, away, byItem, byClueNote, byNote, byLateClue, byClue, byName], tags: [hard]),
            puzzleTexts: [byClue.id: try clues(noted, clue), byLateClue.id: try clues(clue), byClueNote.id: try clues(clue.with("x"), noted),
                          byNote.id: .init(notes: "Look at\nthe lantern"), byItem.id: item],
            seriesLists: [manor.id: try encoder.encode([SeriesList(name: "Things", items: ["Key", "Lantern"])]), farm.id: Data("bad".utf8)]))
    }

    @Test func eachPuzzleIsFoundOnceWithItsFirstReasonInOrder() throws {
        let results = try Self.index().find(.init(text: "lantern"))
        #expect(results.puzzles.map(\.title.text)
            == ["Lantern Light", "Alone", "Late", "Manor 14", "Manor 15", "Shed", "Lantern Shed"])
        #expect(results.puzzles.map(\.reason) == [.title, .notes, .clueNote(Self.noted.id), .clueNote(Self.noted.id), .clue(Self.clue.id), .itemName, .title])
        #expect(results.puzzles.map(\.reasonLine?.text) == [
            nil, "Note: “Look at the lantern”", "Note on clue 2: “or the lantern?”", "Note on clue 1: “or the lantern?”",
            "Clue 1: Cy did not carry the Lantern.", "Has the name Lanterna", nil
        ])
        #expect(results.puzzles.map(\.place) == ["Manor", nil, nil, "Manor, Chapter Two", "Manor", nil, "Manor. Archived"])
        #expect(results.puzzles[4].reasonLine?.found == ["Lantern"] && results.puzzles[0].title.found == ["Lantern"])
        #expect(results.puzzles[3].secondLine?.text == "Clue 2: Cy did not carry the Lantern.")
        #expect(results.puzzlesHeading == "7 puzzles, 1 archived, for “lantern”")
        #expect(results.series.map(\.reasonLine?.text) == ["Has the name Lantern"])
        #expect(results.folders.map(\.place) == ["Farm. Archived"], "its series is archived")
    }

    /// Twelve puzzles share a clue; the one the person wrote about must stand out.
    @Test func aNoteComesBeforeThePuzzlesWithOnlyTheClueAndIsShownWithIt() throws {
        let clue = Clue(text: "Cy goes with Lantern.")
        let clues = try JSONEncoder().encode([clue])
        let puzzles = (1...12).map { Self.puzzle("Manor \($0)", worked: Double($0)) } + [Self.puzzle("Lantern Hall")]
        var texts = Dictionary(uniqueKeysWithValues: puzzles.map { ($0.id, SearchSource.StoredText(clues: clues)) })
        texts[puzzles[6].id]?.notes = "Is the lantern Ada's?"
        texts[puzzles[12].id]?.notes = "Try the lantern first."
        let index = try SearchIndex(SearchSource(library: LibraryContents(puzzles: puzzles), puzzleTexts: texts))
        let found = try index.find(.init(text: "lantern")).puzzles
        #expect(found.map(\.title.text).prefix(4) == ["Lantern Hall", "Manor 7", "Manor 12", "Manor 11"])
        #expect(found[0].reasonLine == nil && found[0].secondLine?.text == "Note: “Try the lantern first.”")
        #expect(found[1].reasonLine?.text == "Note: “Is the lantern Ada's?”" && found[1].reason == .notes, "a tap opens the notes")
        #expect(found[1].secondLine?.text == "Clue 1: Cy goes with Lantern." && found[1].secondLine?.found == ["Lantern"])
        #expect(found.dropFirst(2).allSatisfy { $0.secondLine == nil })
        #expect(SearchResultText.spoken(found[1]) == "Manor 7, Note: “Is the lantern Ada's?”, Clue 1: Cy goes with Lantern.")

        let both = try index.find(.init(text: "manor lantern")).puzzles
        #expect(both.first { $0.title.text == "Manor 7" }?.secondLine?.text == "Note: “Is the lantern Ada's?”")
        let clueOnly = try index.find(.init(text: "cy lantern")).puzzles
        #expect(clueOnly.allSatisfy { $0.reasonLine?.text == "Clue 1: Cy goes with Lantern." }, "a place with every word is the reason")
    }

    @Test func everyWordMustBeInTheSamePuzzle() throws {
        let index = try Self.index()
        #expect(try index.find(.init(text: " LANTERN  manor ")).puzzles.map(\.title.text) == ["Manor 15", "Manor 14"])
        let both = try index.find(.init(text: "cy carry"))
        #expect(both.puzzles.first?.reasonLine?.found == ["Cy", "carry"])
        #expect(try index.find(.init(text: "hard ada")).puzzles.map(\.title.text) == ["Manor 14"], "a tag and a clue")
        let nothing = try index.find(.init(text: "lantrn "))
        #expect(nothing.isEmpty && nothing.nothingFound == "Nothing for “lantrn”")
        #expect(try index.find(.init(text: "clue")).isEmpty, "the words around a reason are not searched")
    }

    @Test func seriesAndFoldersAreFoundByName() throws {
        let index = try Self.index()
        let found = try index.find(.init(text: "ma"))
        #expect(found.series.map(\.title.text) == ["Manor"] && found.series[0].reasonLine == nil)
        #expect(try index.find(.init(text: "farm")).series.map(\.place) == ["Archived"])
        #expect(try index.find(.init(text: "chapter")).folders.map(\.seriesID) == [Self.manor.id])
        #expect(try index.find(.init(text: "manor key")).series.map(\.title.text) == ["Manor"])
    }

    @Test func tagsFilterWithAndWithoutWords() throws {
        let index = try Self.index()
        let tagged = try index.find(.init(tagIDs: [Self.hard.id]))
        #expect(tagged.puzzles.map(\.title.text) == ["Nothing here", "Manor 14"] && tagged.puzzles.allSatisfy { $0.reason == nil })
        #expect(tagged.puzzlesHeading == "2 puzzles tagged Hard")
        let both = try index.find(.init(text: "lantern", tagIDs: [Self.hard.id]))
        #expect(both.puzzles.map(\.title.text) == ["Manor 14"] && both.series.isEmpty && both.folders.isEmpty)
        let byTag = try index.find(.init(text: "hard"))
        #expect(byTag.puzzles.map(\.reasonLine?.text) == ["Tagged Hard", "Tagged Hard"])
        #expect(try index.find(.init(text: "  ")).isEmpty && SearchQuery(text: " ").isEmpty)
    }

    /// Otherwise a heading that still counts them looks as if Archive did nothing.
    @Test func theHeadingSaysHowManyAreArchived() {
        func heading(open: Int, archived: Int, text: String = "", tags: [String] = []) -> String {
            let puzzles = (0..<open + archived).map {
                SearchResult(id: UUID(), title: MarkedText(plain: "Manor"), place: nil, isArchived: $0 >= open)
            }
            return SearchResults(query: .init(text: text), puzzles: puzzles, tagTitles: tags).puzzlesHeading
        }
        #expect(heading(open: 13, archived: 0, text: "lantern") == "13 puzzles for “lantern”")
        #expect(heading(open: 11, archived: 2, text: "lantern") == "13 puzzles, 2 archived, for “lantern”")
        #expect(heading(open: 1, archived: 1, tags: ["Hard"]) == "2 puzzles, 1 archived, tagged Hard")
        #expect(heading(open: 0, archived: 1, tags: ["Hard", "Cozy", "Ash"]) == "1 puzzle, archived, with all 3 tags")
    }

    @Test func oneSeriesOnly() throws {
        let results = try Self.index().find(.init(text: "lantern", seriesID: Self.manor.id))
        #expect(results.puzzles.map(\.title.text) == ["Lantern Light", "Manor 14", "Manor 15", "Lantern Shed"])
        #expect(results.series.isEmpty && results.folders.isEmpty)
    }

    @Test func aCancelledSearchStops() async throws {
        let index = try Self.index()
        let task = Task {
            while !Task.isCancelled { await Task.yield() }
            return try await index.results(for: .init(text: "lantern"))
        }
        task.cancel()
        await #expect(throws: CancellationError.self) { try await task.value }
    }
}

private extension Clue {
    func with(_ text: String) -> Clue { Clue(text: text) }
}

@MainActor
struct SearchStorageTests {
    @Test func theStoresTextIsFoundAndFollowsSaves() async throws {
        let made = try OrganizedLibrary()
        let session = try GridPuzzleSession(record: made.puzzles[2], context: made.container.mainContext)
        session.setNotes("Zoë has it")
        let results = try await made.store.searchIndex().results(for: .init(text: "zoe"))
        #expect(results.puzzles.map(\.place) == ["Manor, Two"] && results.puzzles.first?.reason == .notes)
        #expect(try await made.store.searchIndex().results(for: .init(text: "garden")).puzzles.count == 6)
        #expect(try await made.store.searchIndex().results(for: .init(text: "garden")).series.count == 1)
        try made.store.deleteSeries(made.manor)
        #expect(try await made.store.searchIndex().results(for: .init(text: "garden")).puzzles.map(\.title.text) == ["Alone"])
    }

    @Test func aCancelledIndexStops() async throws {
        let made = try OrganizedLibrary()
        let store = made.store
        let task = Task { try await store.searchIndex() }
        task.cancel()
        await #expect(throws: CancellationError.self) { _ = try await task.value }
    }
}
