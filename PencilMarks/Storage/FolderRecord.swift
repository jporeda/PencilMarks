// The saved form of one folder of a series.

import Foundation
import SwiftData

/// One folder. Puzzles point at it through `PuzzleRecord.folderID`. Folders
/// hold only puzzles of their own series, never folders. All editing goes
/// through `PuzzleStore`.
@Model
final class FolderRecord {
    var id: UUID = UUID()
    /// The `SeriesRecord` it belongs to; a folder never changes series.
    var seriesID: UUID = UUID()
    var title: String = ""
    /// Its place among the series' folders, lowest first.
    var position: Int = 0
    var createdAt: Date = Date()
    /// When the person archived the folder; nil when they haven't.
    var archivedAt: Date?

    init(_ folder: LibraryFolder) {
        id = folder.id
        seriesID = folder.seriesID
        title = folder.title
        position = folder.position
        createdAt = folder.createdAt
        archivedAt = folder.archivedAt
    }
}
