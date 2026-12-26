// Tests that a store saved before series existed opens as it is, with its
// puzzles in no series.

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

@MainActor
struct SeriesMigrationTests {
    @Test func anOlderStoreOpensWithItsPuzzles() throws {
        let folder = FileManager.default.temporaryDirectory
            .appendingPathComponent("series-migration-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        let url = folder.appendingPathComponent("old.store")
        let definition = try JSONEncoder().encode(SamplePuzzle.draft.categories)

        do {
            let schema = Schema([SchemaBeforeSeries.PuzzleRecord.self])
            let old = try ModelContainer(for: schema, configurations: ModelConfiguration(schema: schema, url: url))
            let record = SchemaBeforeSeries.PuzzleRecord(title: "Saved before")
            record.notes = "old notes"
            record.definitionData = definition
            old.mainContext.insert(record)
            try old.mainContext.save()
        }

        let container = try ModelContainer(
            for: PuzzleStore.schema,
            configurations: ModelConfiguration(schema: PuzzleStore.schema, url: url))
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
