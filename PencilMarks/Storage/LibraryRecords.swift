// Copies saved records into the plain values of `LibraryContents`.

import Foundation
import SwiftData

extension LibraryContents {
    /// A copy of records a screen has queried. Archived series and folders
    /// must be among them, or what they hold would count as not archived.
    init(series: [SeriesRecord], folders: [FolderRecord], puzzles: [PuzzleRecord], tags: [TagRecord] = []) {
        self.init(series: series.map(LibrarySeries.init), folders: folders.map(LibraryFolder.init),
                  puzzles: puzzles.map(LibraryPuzzle.init), tags: tags.map(LibraryTag.init))
    }
}

extension LibrarySeries {
    init(_ record: SeriesRecord) {
        self.init(id: record.id, title: record.title, createdAt: record.createdAt, archivedAt: record.archivedAt)
    }
}

extension LibraryFolder {
    init(_ record: FolderRecord) {
        self.init(id: record.id, seriesID: record.seriesID, title: record.title, position: record.position,
                  createdAt: record.createdAt, archivedAt: record.archivedAt)
    }
}

extension LibraryPuzzle {
    init(_ record: PuzzleRecord) {
        self.init(id: record.id, title: record.title, summary: record.summary, createdAt: record.createdAt,
                  updatedAt: record.updatedAt, isFinished: record.isFinished, seriesID: record.seriesID,
                  filing: PuzzleFiling(record))
    }
}

extension PuzzleFiling {
    init(_ record: PuzzleRecord) {
        self.init(folderID: record.folderID, tagIDs: record.tagIDs, archivedAt: record.archivedAt)
    }
}

extension LibraryTag {
    init(_ record: TagRecord) {
        self.init(id: record.id, title: record.title, createdAt: record.createdAt)
    }
}

/// Every record of a store, read once for one action.
struct LibraryRecords {
    let series: [SeriesRecord]
    let folders: [FolderRecord]
    let puzzles: [PuzzleRecord]
    let tags: [TagRecord]

    init(in context: ModelContext) throws {
        series = try context.fetch(FetchDescriptor<SeriesRecord>())
        folders = try context.fetch(FetchDescriptor<FolderRecord>())
        puzzles = try context.fetch(FetchDescriptor<PuzzleRecord>())
        tags = try context.fetch(FetchDescriptor<TagRecord>())
    }

    var contents: LibraryContents { LibraryContents(series: series, folders: folders, puzzles: puzzles, tags: tags) }
}
