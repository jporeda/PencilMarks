// The saved form of one puzzle series: its name and its lists of names.

import Foundation
import SwiftData

/// One saved series. Puzzles point at it through `PuzzleRecord.seriesID`
/// and keep their own copy of every name, so nothing here is read when a
/// puzzle is opened. All editing goes through `PuzzleStore`.
@Model
final class SeriesRecord {
    var id: UUID = UUID()
    var title: String = ""
    /// The series' `SeriesList` values in order, JSON encoded.
    var listsData: Data = Data()
    var createdAt: Date = Date()
    /// When the series' name or lists last changed.
    var updatedAt: Date = Date()
    /// True once the series has been ready for the app to make a puzzle, or
    /// has had one; its page then never goes back to guiding the person. Nil
    /// until then, and in a series saved before this was stored.
    var isSetUp: Bool?
    /// When the person archived the series; nil when they haven't. Nothing
    /// in its puzzles and folders changes with it.
    var archivedAt: Date?
    /// The `StoredFormat` version of the name and lists; nil for the first
    /// format. A newer one than `StoredFormat.current` is never written by
    /// this version of the app.
    var formatVersion: Int?

    init(title: String) {
        self.title = title
    }

    /// The series as a value to show and edit. Save an edited value with
    /// `PuzzleStore.updateSeries`.
    func series() throws -> PuzzleSeries {
        let lists = listsData.isEmpty ? [] : try JSONDecoder().decode([SeriesList].self, from: listsData)
        return PuzzleSeries(id: id, name: title, lists: lists)
    }

    /// A newer version of the app saved this series: its name and lists
    /// can be shown here and not changed.
    var isFromNewerVersion: Bool { StoredFormat.isNewer(formatVersion) }
}
