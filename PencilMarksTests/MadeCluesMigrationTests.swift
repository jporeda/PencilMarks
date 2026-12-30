// A store saved before clue data and places were kept opens with every
// puzzle, mark and history as it was.

import Foundation
import SwiftData
import Testing
@testable import PencilMarks

/// The stored shape before made clues and places.
enum SchemaBeforeMadeClues {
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
struct MadeCluesMigrationTests {
    @Test func anOlderStoreKeepsItsPuzzlesMarksAndHistory() throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("made-clues-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        let url = folder.appendingPathComponent("old.store")
        let square = #"{"a":{"category":0,"item":1},"b":{"category":1,"item":4}}"#
        let clueID = "00000000-0000-0000-0000-000000000001"
        let worked = Date(timeIntervalSince1970: 1_000_000)
        let seriesID = UUID()

        do {
            let schema = Schema([SchemaBeforeMadeClues.PuzzleRecord.self, SeriesRecord.self])
            let old = try ModelContainer(for: schema, configurations: ModelConfiguration(schema: schema, url: url, cloudKitDatabase: .none))
            for number in 1...3 {
                let record = SchemaBeforeMadeClues.PuzzleRecord(title: "Manor \(number)")
                record.updatedAt = worked
                record.notes = "notes \(number)"
                record.seriesID = seriesID
                record.definitionData = try JSONEncoder().encode(Manor.definition)
                record.helpData = Data(#"{"fillCrosses":false,"flagMistakes":false,"carryMatches":false}"#.utf8)
                record.workData = Data("""
                {"marks":[\(square),"yes"],"redoStack":[],
                 "undoStack":[{"address":\(square),"from":"blank","to":"no"},{"address":\(square),"from":"no","to":"yes"}]}
                """.utf8)
                record.cluesData = Data("""
                [{"id":"\(clueID)","text":"Ben goes with Hall.","isDone":false,"isHighlighted":true,"note":"n"}]
                """.utf8)
                old.mainContext.insert(record)
            }
            try old.mainContext.save()
        }

        // Opened, changed, and opened once more.
        for pass in 1...2 {
            let container = try ModelContainer(
                for: PuzzleStore.schema, configurations: ModelConfiguration(schema: PuzzleStore.schema, url: url, cloudKitDatabase: .none))
            let sort = SortDescriptor(\PencilMarks.PuzzleRecord.title)
            let puzzles = try container.mainContext.fetch(FetchDescriptor(sortBy: [sort]))
            #expect(puzzles.map(\.title) == ["Manor 1", "Manor 2", "Manor 3"])
            #expect(puzzles.allSatisfy { $0.seriesID == seriesID && $0.madeCluesData == nil })
            let record = try #require(puzzles.first)
            let session = try GridPuzzleSession(record: record, context: container.mainContext)
            let benHall = TestGrid.cell(0, 1, 1, 4)
            #expect(session.notes == "notes 1")
            #expect(session.clues.map(\.state) == [.partlyDone])
            #expect(session.checkBlocker == .madeEarlier)
            #expect(session.place.section == GridBlock(rowCategory: 0, columnCategory: 1))
            if pass == 1 {
                #expect(record.updatedAt == worked, "opening is not work")
                #expect(session.work.mark(at: benHall) == .yes)
                session.undo()
            }
            #expect(session.work.mark(at: benHall) == .no)
            #expect(session.canUndo && session.canRedo)
        }
    }
}
