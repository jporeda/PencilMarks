// A store saved before folders, tags and the Archive opens with everything
// as it was, nothing archived, and can be organized.

import Foundation
import SwiftData
import Testing
@testable import PencilMarks

/// The stored shape before folders, tags and the Archive.
enum SchemaBeforeFolders {
    @Model
    final class SeriesRecord {
        var id: UUID = UUID()
        var title: String = ""
        var listsData: Data = Data()
        var createdAt: Date = Date()
        var updatedAt: Date = Date()
        var isSetUp: Bool?

        init(title: String) { self.title = title }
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
        var madeCluesData: Data?
        var placeData: Data?
        var summary: String = ""
        var seriesID: UUID?

        init(title: String) { self.title = title }
    }
}

@MainActor
struct OrganizeMigrationTests {
    @Test func anEarlierStoreOpensAndCanBeOrganized() throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("folders-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        let url = folder.appendingPathComponent("old.store")
        let worked = Date(timeIntervalSince1970: 1_000_000)
        let seriesID: UUID

        do {
            let schema = Schema([SchemaBeforeFolders.PuzzleRecord.self, SchemaBeforeFolders.SeriesRecord.self])
            let old = try ModelContainer(for: schema, configurations: ModelConfiguration(schema: schema, url: url))
            let series = SchemaBeforeFolders.SeriesRecord(title: "Manor")
            series.listsData = try JSONEncoder().encode([SeriesList(name: "People", items: ["Ada"])])
            series.isSetUp = true
            seriesID = series.id
            old.mainContext.insert(series)
            for number in 1...3 {
                let record = SchemaBeforeFolders.PuzzleRecord(title: "Manor \(number)")
                record.updatedAt = worked
                record.notes = "notes \(number)"
                record.seriesID = series.id
                record.definitionData = try JSONEncoder().encode(Manor.definition)
                record.cluesData = try JSONEncoder().encode([Clue(text: "Ben goes with Hall.")])
                record.workData = try JSONEncoder().encode(GridWork(marks: Manor.marks(Manor.stuck)))
                record.helpData = try JSONEncoder().encode(HelpSettings.none)
                old.mainContext.insert(record)
            }
            try old.mainContext.save()
        }

        // Opened and organized, then opened once more.
        for pass in 1...2 {
            let container = try ModelContainer(
                for: PuzzleStore.schema, configurations: ModelConfiguration(schema: PuzzleStore.schema, url: url))
            let store = PuzzleStore(context: container.mainContext)
            let library = try store.libraryContents()
            #expect(library.series.map(\.title) == ["Manor"] && library.puzzles.count == 3)
            #expect(library.puzzles.allSatisfy { $0.updatedAt == worked && $0.seriesID == seriesID })
            let record = try #require(try container.mainContext.fetch(FetchDescriptor<PencilMarks.PuzzleRecord>()).first { $0.title == "Manor 1" })
            let session = try GridPuzzleSession(record: record, context: container.mainContext)
            #expect(session.notes == "notes 1" && session.work.marks == Manor.marks(Manor.stuck))
            #expect(try #require(try store.series(withID: seriesID)).series().lists.map(\.items) == [["Ada"]])
            if pass == 1 {
                #expect(library.folders.isEmpty && library.tags.isEmpty && library.openPuzzles.count == 3)
                #expect(library.puzzles.allSatisfy { $0.filing == PuzzleFiling() })
                try store.makeFolder(named: "One", in: seriesID, with: [record.id])
                try store.makeTag(named: "Hard", on: [record.id])
                try store.archive(.init(series: [seriesID]))
            } else {
                #expect(library.puzzles(inFolder: try #require(library.folders.first).id).map(\.title) == ["Manor 1"])
                #expect(library.tagUses().map(\.allCount) == [1] && library.openSeries.isEmpty)
            }
        }
    }
}
