// A store saved before the format version was kept opens with every puzzle
// and series as it was, counted as this version's own, and can be worked on.

import Foundation
import SwiftData
import Testing
@testable import PencilMarks

/// The stored shape before `formatVersion`.
enum SchemaBeforeFormat {
    @Model
    final class SeriesRecord {
        var id: UUID = UUID()
        var title: String = ""
        var listsData: Data = Data()
        var createdAt: Date = Date()
        var updatedAt: Date = Date()
        var isSetUp: Bool?
        var archivedAt: Date?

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
        var folderID: UUID?
        var tagIDs: [UUID] = []
        var archivedAt: Date?

        init(title: String) { self.title = title }
    }

    @Model
    final class FolderRecord {
        var id: UUID = UUID()
        var seriesID: UUID = UUID()
        var title: String = ""
        var position: Int = 0
        var createdAt: Date = Date()
        var archivedAt: Date?

        init(title: String, seriesID: UUID) {
            self.title = title
            self.seriesID = seriesID
        }
    }

    @Model
    final class TagRecord {
        var id: UUID = UUID()
        var title: String = ""
        var createdAt: Date = Date()

        init(title: String) { self.title = title }
    }

    static let schema = Schema([PuzzleRecord.self, SeriesRecord.self, FolderRecord.self, TagRecord.self])
}

@MainActor
struct FormatMigrationTests {
    @Test func anEarlierStoreOpensAsThisVersionsOwnAndANewerMarkIsKept() throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent("format-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: directory) }
        let url = directory.appendingPathComponent("old.store")
        let worked = Date(timeIntervalSince1970: 1_000_000)
        let seriesID: UUID, folderID: UUID, tagID: UUID

        do {
            let old = try ModelContainer(for: SchemaBeforeFormat.schema,
                                         configurations: ModelConfiguration(schema: SchemaBeforeFormat.schema, url: url))
            let series = SchemaBeforeFormat.SeriesRecord(title: "Manor")
            series.listsData = try JSONEncoder().encode([SeriesList(name: "People", items: ["Ada"])])
            let folder = SchemaBeforeFormat.FolderRecord(title: "One", seriesID: series.id)
            let tag = SchemaBeforeFormat.TagRecord(title: "Hard")
            (seriesID, folderID, tagID) = (series.id, folder.id, tag.id)
            old.mainContext.insert(series)
            old.mainContext.insert(folder)
            old.mainContext.insert(tag)
            for number in 1...2 {
                let record = SchemaBeforeFormat.PuzzleRecord(title: "Manor \(number)")
                record.updatedAt = worked
                record.notes = "notes \(number)"
                record.seriesID = series.id
                record.folderID = folder.id
                record.tagIDs = [tag.id]
                record.definitionData = try JSONEncoder().encode(Manor.definition)
                record.cluesData = try JSONEncoder().encode([Clue(text: "Ben goes with Hall.")])
                record.workData = try JSONEncoder().encode(GridWork(marks: Manor.marks(Manor.stuck)))
                record.helpData = try JSONEncoder().encode(HelpSettings.none)
                old.mainContext.insert(record)
            }
            try old.mainContext.save()
        }

        // Opened and worked on, then opened once more.
        for pass in 1...2 {
            let container = try PuzzleStore.makeContainer(at: url)
            let context = container.mainContext
            let store = PuzzleStore(context: context)
            let puzzles = try context.fetch(FetchDescriptor<PencilMarks.PuzzleRecord>()).sorted { $0.title < $1.title }
            let series = try #require(try store.series(withID: seriesID))
            #expect(puzzles.map(\.title) == ["Manor 1", "Manor 2"])
            #expect(puzzles.allSatisfy { $0.seriesID == seriesID && $0.folderID == folderID && $0.tagIDs == [tagID] })
            #expect(try series.series().lists.map(\.items) == [["Ada"]])
            if pass == 1 {
                #expect(puzzles.allSatisfy { $0.formatVersion == nil && !$0.isFromNewerVersion && $0.updatedAt == worked })
                #expect(series.formatVersion == nil && !series.isFromNewerVersion)
                let session = try GridPuzzleSession(record: puzzles[0], context: context)
                #expect(session.lock == nil && session.work.marks == Manor.marks(Manor.stuck))
                session.setNotes("worked on after the update")
                #expect(session.saveError == nil)
                try store.renameSeries(series, to: "Mansion")
                // What a newer version of the app would leave behind.
                puzzles[1].formatVersion = StoredFormat.current + 1
                try context.save()
            } else {
                #expect(puzzles[0].notes == "worked on after the update" && series.title == "Mansion")
                #expect(!puzzles[0].isFromNewerVersion && puzzles[1].isFromNewerVersion)
                let session = try GridPuzzleSession(record: puzzles[1], context: context)
                #expect(session.lock == .newerVersion && session.notes == "notes 2")
                session.setNotes("not from here")
                #expect(puzzles[1].notes == "notes 2" && puzzles[1].updatedAt == worked)
            }
        }
    }
}
