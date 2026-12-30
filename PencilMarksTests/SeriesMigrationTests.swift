// Tests that stores saved in earlier shapes open as they are: one from
// before series, and one from before items had icons and setup was noted.

import Foundation
import SwiftData
import Testing
@testable import PencilMarks

/// The stored shape before series: `PuzzleRecord` without a series id, and
/// no series records.
enum SchemaBeforeSeries {
    @Model
    final class PuzzleRecord {
        var id: UUID = UUID()
        var title: String = ""
        var kindRaw: String = "logicGrid"
        var createdAt: Date = Date()
        var updatedAt: Date = Date()
        var isFinished: Bool = false
        var notes: String = ""
        var cluesData: Data = Data()
        var definitionData: Data = Data()
        var workData: Data = Data()
        var helpData: Data = Data()
        var summary: String = ""

        init(title: String) {
            self.title = title
        }
    }
}

/// The stored shape before a series noted that it is set up.
enum SchemaBeforeSetup {
    @Model
    final class SeriesRecord {
        var id: UUID = UUID()
        var title: String = ""
        var listsData: Data = Data()
        var createdAt: Date = Date()
        var updatedAt: Date = Date()

        init(title: String) {
            self.title = title
        }
    }

    @Model
    final class PuzzleRecord {
        var id: UUID = UUID()
        var title: String = ""
        var kindRaw: String = "logicGrid"
        var createdAt: Date = Date()
        var updatedAt: Date = Date()
        var isFinished: Bool = false
        var notes: String = ""
        var cluesData: Data = Data()
        var definitionData: Data = Data()
        var workData: Data = Data()
        var helpData: Data = Data()
        var summary: String = ""
        var seriesID: UUID?

        init(title: String) {
            self.title = title
        }
    }
}

@MainActor
struct SeriesMigrationTests {
    @Test func aSeriesSavedBeforeLetterIconsOpensAndCanBeEdited() throws {
        let folder = FileManager.default.temporaryDirectory
            .appendingPathComponent("series-migration-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        let url = folder.appendingPathComponent("old.store")
        let (people, rooms) = (UUID().uuidString, UUID().uuidString)
        // As written before items had icons, and as written with symbols only.
        let lists = Data(#"""
        [{"id":"\#(people)","name":"People","items":["Ada","Abe"]},
         {"id":"\#(rooms)","name":"Rooms","items":["Attic"],"icons":{"attic":{"symbol":"star.fill","color":"blue"}}}]
        """#.utf8)
        let definition = try JSONEncoder().encode(GridDefinition(categories: SamplePuzzle.draft.categories))
        let work = Data("marks".utf8)

        do {
            let schema = Schema([SchemaBeforeSetup.SeriesRecord.self, SchemaBeforeSetup.PuzzleRecord.self])
            let old = try ModelContainer(for: schema, configurations: ModelConfiguration(schema: schema, url: url, cloudKitDatabase: .none))
            let record = SchemaBeforeSetup.SeriesRecord(title: "Manor")
            record.listsData = lists
            let puzzle = SchemaBeforeSetup.PuzzleRecord(title: "Manor 1")
            puzzle.definitionData = definition
            puzzle.workData = work
            puzzle.seriesID = record.id
            old.mainContext.insert(record)
            old.mainContext.insert(puzzle)
            try old.mainContext.save()
        }

        let container = try ModelContainer(
            for: PuzzleStore.schema,
            configurations: ModelConfiguration(schema: PuzzleStore.schema, url: url, cloudKitDatabase: .none))
        let store = PuzzleStore(context: container.mainContext)
        let record = try #require(try store.allSeries().first)
        #expect(record.isSetUp == nil)
        let series = try record.series()
        #expect(series.lists.map(\.name) == ["People", "Rooms"])
        #expect(series.lists[0].items == ["Ada", "Abe"])
        #expect(series.lists[0].icon(for: "Ada").isLetter)
        #expect(series.lists[0].icon(for: "Ada").color != series.lists[0].icon(for: "Abe").color)
        #expect(series.lists[1].icon(for: "Attic") == ItemIcon(symbol: "star.fill", color: .blue))

        let category = CategoryEditor(editor: SeriesEditor(context: container.mainContext), series: series,
                                      category: series.lists[0].id)
        category.name = "Guests"
        #expect(category.commitName())
        #expect(category.addItem("Cy", category.suggestedIcon(for: "Cy")) == nil)
        category.deleteItem("Ada")
        #expect(try record.series().lists[0].items == ["Abe", "Cy"])
        let puzzle = try #require(try store.puzzles(in: record).first)
        #expect(puzzle.definitionData == definition, "a saved puzzle keeps its names")
        #expect(puzzle.workData == work, "and its marks")

        try store.delete(puzzle)
        #expect(record.isSetUp == true, "a series that had a puzzle is not guided again")
    }

    @Test func anOlderStoreOpensWithItsPuzzles() throws {
        let folder = FileManager.default.temporaryDirectory
            .appendingPathComponent("series-migration-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        let url = folder.appendingPathComponent("old.store")
        let definition = try JSONEncoder().encode(SamplePuzzle.draft.categories)

        do {
            let schema = Schema([SchemaBeforeSeries.PuzzleRecord.self])
            let old = try ModelContainer(for: schema, configurations: ModelConfiguration(schema: schema, url: url, cloudKitDatabase: .none))
            let record = SchemaBeforeSeries.PuzzleRecord(title: "Saved before")
            record.notes = "old notes"
            record.definitionData = definition
            old.mainContext.insert(record)
            try old.mainContext.save()
        }

        let container = try ModelContainer(
            for: PuzzleStore.schema,
            configurations: ModelConfiguration(schema: PuzzleStore.schema, url: url, cloudKitDatabase: .none))
        let store = PuzzleStore(context: container.mainContext)
        let puzzles = try container.mainContext.fetch(FetchDescriptor<PencilMarks.PuzzleRecord>())
        #expect(puzzles.count == 1)
        let puzzle = try #require(puzzles.first)
        #expect(puzzle.title == "Saved before")
        #expect(puzzle.notes == "old notes")
        #expect(puzzle.definitionData == definition)
        #expect(puzzle.seriesID == nil)
        #expect(try store.allSeries().isEmpty)

        let series = try store.createSeries(named: "Manor")
        puzzle.seriesID = series.id
        try container.mainContext.save()
        #expect(try store.puzzles(in: series).map(\.title) == ["Saved before"])
    }
}
