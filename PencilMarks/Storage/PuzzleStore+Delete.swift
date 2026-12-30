// Deleting forever. There is no Undo for anything here, so a screen asks
// first, with the words of `deleteQuestion(about:)`.

import Foundation
import SwiftData

extension PuzzleStore {
    /// What to ask before deleting these; nil when none of them is there any more.
    func deleteQuestion(about chosen: LibrarySelection) throws -> DeleteQuestion? {
        let records = try LibraryRecords(in: context)
        // A series that can't be read can still be deleted; its categories just aren't counted.
        let categories = records.series.filter { chosen.series.contains($0.id) }
            .map { (try? $0.series())?.lists.count ?? 0 }.reduce(0, +)
        return DeleteQuestion(about: chosen, in: records.contents, categoryCount: categories,
                              photoCount: try photoCount(inSeries: chosen.series))
    }

    /// Deletes puzzles, series and archived folders in one step. A series
    /// goes with its puzzles, folders, photos and all of them that are archived, a
    /// folder with its puzzles. Tags stay. What is gone already is passed
    /// over; a folder that is not archived is refused, since `deleteFolder(_:)` keeps its puzzles.
    func deleteForever(_ chosen: LibrarySelection) throws {
        let records = try LibraryRecords(in: context)
        let library = records.contents
        let live = library.folders.first { chosen.folders.contains($0.id) && !library.isArchived($0) }
        if let live { throw OrganizeProblem.folderNotArchived(live.title) }

        let going = Set(library.puzzlesDeleted(with: chosen).map(\.id))
        let leaving = Set(records.puzzles.filter { going.contains($0.id) }.compactMap(\.seriesID))
        for series in records.series {
            if chosen.series.contains(series.id) {
                try deletePhotos(inSeries: series.id)
                context.delete(series)
            } else if leaving.contains(series.id) {
                // It has had a puzzle, so its page never goes back to guiding the person.
                series.isSetUp = true
            }
        }
        for folder in records.folders where chosen.folders.contains(folder.id) || chosen.series.contains(folder.seriesID) {
            context.delete(folder)
        }
        for puzzle in records.puzzles where going.contains(puzzle.id) { context.delete(puzzle) }
        try saveOrRollBack()
    }

    /// Deletes a puzzle and all the work on it.
    func delete(_ record: PuzzleRecord) throws {
        try deleteForever(LibrarySelection(puzzles: [record.id]))
    }

    /// Deletes a series with its puzzles, its folders and everything of it in the Archive.
    func deleteSeries(_ record: SeriesRecord) throws {
        try deleteForever(LibrarySelection(series: [record.id]))
    }
}
