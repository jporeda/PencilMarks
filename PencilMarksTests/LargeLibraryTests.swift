// 150 worked-on puzzles in 14 folders, saved on disk: every action does
// what it should at that size. The times are printed, not judged, since
// they depend on what else the computer is doing.

import Foundation
import SwiftData
import Testing
@testable import PencilMarks

@MainActor
struct LargeLibraryTests {
    private func timed<T>(_ name: String, _ work: () throws -> T) rethrows -> T {
        let start = ContinuousClock.now
        defer { print("TIME \(name): \((ContinuousClock.now - start).formatted(.units(allowed: [.milliseconds])))") }
        return try work()
    }

    private func timed<T>(_ name: String, _ work: () async throws -> T) async rethrows -> T {
        let start = ContinuousClock.now
        defer { print("TIME \(name): \((ContinuousClock.now - start).formatted(.units(allowed: [.milliseconds])))") }
        return try await work()
    }

    /// Fills a store with a series of 150 puzzles, each with 20 clues, notes and a full grid of marks.
    private func fill(_ url: URL) throws -> UUID {
        let container = try open(url)
        let store = PuzzleStore(context: container.mainContext)
        let series = try store.createSeries(named: "Manor")
        let folders = try (1...14).map { try store.makeFolder(named: "Chapter \($0)", in: series.id).id }
        let tags = try ["Hard", "Cozy"].map { try store.makeTag(named: $0).id }
        let texts = (1...20).map { "Clue text \($0): the person in the Attic did not carry the Lantern, but Ben came before Dot." }
        let draft = PuzzleDraft(title: "x", categories: Manor.definition.categories, clueTexts: texts)
        var work = GridWork(marks: Manor.marks(Manor.solved))
        for row in 0..<5 { for column in 0..<5 { work.setMark(.no, at: CellAddress(ItemRef(category: 0, item: row), ItemRef(category: 1, item: column))) } }
        let marks = try JSONEncoder().encode(work)
        for number in 1...150 {
            let record = try store.insertGridPuzzle(from: draft, in: series, made: [])
            record.title = "Manor \(number)"
            record.workData = marks
            record.notes = String(repeating: "Something about the kitchen. ", count: 20) + (number == 77 ? "Zoë!" : "")
            record.folderID = number <= 140 ? folders[number % 14] : nil
            record.tagIDs = number % 3 == 0 ? tags : number % 3 == 1 ? [tags[1]] : []
        }
        try container.mainContext.save()
        return series.id
    }

    private func open(_ url: URL) throws -> ModelContainer {
        try ModelContainer(for: PuzzleStore.schema, configurations: ModelConfiguration(schema: PuzzleStore.schema, url: url))
    }

    @Test func everythingWorksWith150Puzzles() async throws {
        let place = FileManager.default.temporaryDirectory.appendingPathComponent("large-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: place, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: place) }
        let url = place.appendingPathComponent("a.store")
        let seriesID = try fill(url)
        let container = try open(url)
        let store = PuzzleStore(context: container.mainContext)

        let library = try timed("first read of the library") { try store.libraryContents() }
        let page = try #require(timed("series page") { SeriesPage(of: seriesID, in: library) })
        #expect(page.puzzleIDs.count == 150, "Select All takes those in closed folders")
        let all = Set(page.puzzleIDs)
        let hard = try #require(library.tags.last).id, folder = try #require(library.folders.first).id

        let actions: [(String, () throws -> OrganizeUndo?)] = [
            ("tag 150", { try store.setTag(hard, isOn: true, for: all) }), ("move 150", { try store.movePuzzles(all, toFolder: folder) }),
            ("archive 150", { try store.archive(.init(puzzles: all)) }), ("archive the series", { try store.archive(.init(series: [seriesID])) }),
            ("delete a tag", { try store.deleteTag(hard) })
        ]
        for (name, action) in actions {
            let undo = try #require(try timed(name, action))
            try timed("undo: \(name)") { try store.undo(undo) }
            #expect(try PuzzleStore(context: ModelContext(container)).libraryContents().puzzles.sorted { $0.id.uuidString < $1.id.uuidString }
                == library.puzzles.sorted { $0.id.uuidString < $1.id.uuidString })
        }

        let index = try await timed("search: index") { try await store.searchIndex() }
        #expect(try await timed("search: one letter, all match") { try await index.results(for: .init(text: "e")) }.puzzles.count == 150)
        #expect(try await timed("search: in every clue") { try await index.results(for: .init(text: "lantern attic")) }.puzzles.count == 150)
        #expect(try await timed("search: one note") { try await index.results(for: .init(text: "zoe")) }.puzzles.map(\.title.text) == ["Manor 77"])

        #expect(try timed("question") { try store.deleteQuestion(about: .init(series: [seriesID])) }?.text.contains("its 150 puzzles") == true)
        try timed("delete the series") { try store.deleteForever(.init(series: [seriesID])) }
        let left = try PuzzleStore(context: ModelContext(container)).libraryContents()
        #expect(left.puzzles.isEmpty && left.folders.isEmpty && left.tags.count == 2)
    }
}
