// What the series screens ask the store to do. Each action answers with
// the wording of what went wrong, or nil when it worked, so a screen only
// has to show it.

import Foundation
import SwiftData

/// Edits series and puts puzzles in and out of them through `PuzzleStore`.
@MainActor
struct SeriesEditor {
    let store: PuzzleStore

    init(context: ModelContext) {
        store = PuzzleStore(context: context)
    }

    /// Changes a series and saves it. Nothing is saved when the change or
    /// the store refuses it.
    func change(_ record: SeriesRecord, _ edit: (inout PuzzleSeries) throws -> Void) -> String? {
        failure {
            var series = try record.series()
            try edit(&series)
            try store.updateSeries(record, to: series)
        }
    }

    /// The same for a series known by its id. `onSaved` gets the series as it is saved.
    func change(seriesWithID id: UUID, _ edit: (inout PuzzleSeries) throws -> Void,
                onSaved: (PuzzleSeries) -> Void) -> String? {
        failure {
            guard let record = try store.series(withID: id) else { throw SeriesProblem.notFound }
            var series = try record.series()
            try edit(&series)
            try store.updateSeries(record, to: series)
            onSaved(series)
        }
    }

    /// Makes a series with no categories yet. `onCreated` gets its id once it is saved.
    func create(named name: String, onCreated: (UUID) -> Void) -> String? {
        failure { onCreated(try store.createSeries(named: name).id) }
    }

    /// Deletes a series. Its puzzles stay and are in no series afterwards.
    func delete(_ record: SeriesRecord) -> String? {
        failure { try store.deleteSeries(record) }
    }

    /// Puts a puzzle in a series, moving it out of the one it was in.
    func add(_ puzzle: PuzzleRecord, to series: SeriesRecord) -> String? {
        failure { try store.add(puzzle, to: series) }
    }

    /// Makes a series and puts a puzzle in it. When the puzzle can't be
    /// added the new series is not kept.
    func add(_ puzzle: PuzzleRecord, toNewSeriesNamed name: String) -> String? {
        failure {
            let series = try store.createSeries(named: name)
            do {
                try store.add(puzzle, to: series)
            } catch {
                try? store.deleteSeries(series)
                throw error
            }
        }
    }

    /// Takes a puzzle out of its series.
    func removeFromSeries(_ puzzle: PuzzleRecord) -> String? {
        failure { try store.removeFromSeries(puzzle) }
    }

    /// Runs `work` and words whatever it throws. A `SeriesProblem` gives its own wording.
    private func failure(_ work: () throws -> Void) -> String? {
        do {
            try work()
            return nil
        } catch {
            return error.localizedDescription
        }
    }
}
