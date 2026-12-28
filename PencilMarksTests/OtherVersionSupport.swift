// Shared by the tests of data another device or another version of the app
// wrote: everything a session and a record hold, walked so that a new field
// can't be left out, and a second device with a context of its own.

import Foundation
import SwiftData
import Testing
@testable import PencilMarks

/// Every stored property of a session by name, as values that can be compared.
@MainActor
enum SessionFields {
    /// What a session is given, not what it holds about the puzzle.
    static let given: Set = ["record", "context", "slideTip", "now", "saver", "_$observationRegistrar"]

    static func all(of session: GridPuzzleSession) -> [String: AnyHashable] {
        var fields: [String: AnyHashable] = [:]
        for child in Mirror(reflecting: session).children {
            guard let label = child.label, !given.contains(label) else { continue }
            if label == "deletedClue" {
                // A tuple can't be compared as it is.
                fields[label] = session.deletedClue.map { [AnyHashable($0.clue), AnyHashable($0.index), AnyHashable($0.wasBeingRead)] }
            } else if let value = child.value as? AnyHashable {
                fields[label] = value
            } else {
                Issue.record("\(label) can't be compared: make it Hashable, or say here how to compare it")
            }
        }
        return fields
    }

    /// The names of the fields that differ between two sessions.
    static func differing(_ one: GridPuzzleSession, _ other: GridPuzzleSession) -> Set<String> {
        let first = all(of: one), second = all(of: other)
        return Set(first.keys).union(second.keys).filter { first[$0] != second[$0] }
    }
}

/// Every stored field of a puzzle or a series by name.
@MainActor
enum RecordFields {
    static let puzzle: [String: (PuzzleRecord) -> AnyHashable] = [
        "id": { $0.id }, "title": { $0.title }, "kindRaw": { $0.kindRaw }, "createdAt": { $0.createdAt },
        "updatedAt": { $0.updatedAt }, "isFinished": { $0.isFinished }, "notes": { $0.notes },
        "cluesData": { $0.cluesData }, "statementsData": { $0.statementsData }, "definitionData": { $0.definitionData }, "workData": { $0.workData },
        "helpData": { $0.helpData }, "madeCluesData": { $0.madeCluesData }, "placeData": { $0.placeData },
        "summary": { $0.summary }, "seriesID": { $0.seriesID }, "folderID": { $0.folderID }, "tagIDs": { $0.tagIDs },
        "archivedAt": { $0.archivedAt }, "formatVersion": { $0.formatVersion }, "itemEditsData": { $0.itemEditsData },
    ]
    /// The fields that put a puzzle in a folder, under tags or in the Archive.
    static let organizing: Set = ["folderID", "tagIDs", "archivedAt"]

    static let series: [String: (SeriesRecord) -> AnyHashable] = [
        "id": { $0.id }, "title": { $0.title }, "listsData": { $0.listsData }, "createdAt": { $0.createdAt },
        "updatedAt": { $0.updatedAt }, "isSetUp": { $0.isSetUp }, "archivedAt": { $0.archivedAt },
        "formatVersion": { $0.formatVersion },
    ]

    /// The puzzle as it is really saved, read through a new context.
    static func saved(_ id: UUID, in container: ModelContainer) throws -> [String: AnyHashable] {
        let record = try #require(try ModelContext(container).fetch(FetchDescriptor<PuzzleRecord>(predicate: #Predicate { $0.id == id })).first)
        return puzzle.mapValues { $0(record) }
    }

    static func savedSeries(_ id: UUID, in container: ModelContainer) throws -> [String: AnyHashable] {
        let record = try #require(try ModelContext(container).fetch(FetchDescriptor<SeriesRecord>(predicate: #Predicate { $0.id == id })).first)
        return series.mapValues { $0(record) }
    }

    static func names(of entity: String) throws -> Set<String> {
        Set(try #require(PuzzleStore.schema.entities.first { $0.name == entity }).attributes.map(\.name))
    }
}

/// Another device: a context of its own on the same store.
@MainActor
struct OtherDevice {
    let container: ModelContainer
    let context: ModelContext

    init(_ container: ModelContainer) {
        self.container = container
        context = ModelContext(container)
    }

    func puzzle(_ id: UUID) throws -> PuzzleRecord {
        try #require(try context.fetch(FetchDescriptor<PuzzleRecord>(predicate: #Predicate { $0.id == id })).first)
    }

    func series(_ id: UUID) throws -> SeriesRecord {
        try #require(try context.fetch(FetchDescriptor<SeriesRecord>(predicate: #Predicate { $0.id == id })).first)
    }

    /// Opens the puzzle there, a minute later than here.
    func session(_ id: UUID) throws -> GridPuzzleSession {
        try GridPuzzleSession(record: try puzzle(id), context: context, now: { Date().addingTimeInterval(60) })
    }

    /// Saves what a newer version, or a damaged copy, would: parts this version can't read.
    func writeUnreadable(_ id: UUID) throws {
        let record = try puzzle(id)
        record.workData = Data("not this version's marks".utf8)
        record.updatedAt = Date().addingTimeInterval(120)
        try context.save()
    }

    /// Marks the puzzle as saved by a newer version of the app.
    func markNewer(_ id: UUID) throws {
        try puzzle(id).formatVersion = StoredFormat.current + 1
        try context.save()
    }

    /// Waits until this device's copy of the puzzle shows what the other one
    /// saved. It reads the store again, as a screen's query does when the store changes.
    func arrive(at record: PuzzleRecord, until isThere: (PuzzleRecord) -> Bool) async throws {
        let id = record.id
        for _ in 0..<200 {
            _ = try container.mainContext.fetch(FetchDescriptor<PuzzleRecord>(predicate: #Predicate { $0.id == id }))
            if isThere(record) { return }
            try await Task.sleep(for: .milliseconds(10))
        }
        Issue.record("the other device's change never reached this one")
    }

    /// Marks a series as saved by a newer version of the app, and waits for that to show here.
    func markNewer(_ record: SeriesRecord) async throws {
        let id = record.id
        try series(id).formatVersion = StoredFormat.current + 1
        try context.save()
        for _ in 0..<200 {
            _ = try container.mainContext.fetch(FetchDescriptor<SeriesRecord>(predicate: #Predicate { $0.id == id }))
            if record.isFromNewerVersion { return }
            try await Task.sleep(for: .milliseconds(10))
        }
        Issue.record("the other device's change never reached this one")
    }
}
