// Creates and edits puzzle series, and puts puzzles in and out of them. A puzzle keeps its own names: nothing here changes a saved
// puzzle's names, clues or marks.

import Foundation
import SwiftData

extension PuzzleStore {
    /// Every series, by name, archived ones too.
    func allSeries() throws -> [SeriesRecord] {
        try context.fetch(FetchDescriptor<SeriesRecord>())
            .sorted { $0.title.localizedCaseInsensitiveCompare($1.title) == .orderedAscending }
    }

    /// The series that are not archived, by name: those a puzzle can be put in.
    func openSeries() throws -> [SeriesRecord] { try allSeries().filter { $0.archivedAt == nil } }

    /// The series with this id, or nil when it has been deleted.
    func series(withID id: UUID) throws -> SeriesRecord? {
        try context.fetch(FetchDescriptor<SeriesRecord>(predicate: #Predicate { $0.id == id })).first
    }

    /// The series a puzzle is in, or nil when it is in none.
    func series(for puzzle: PuzzleRecord) throws -> SeriesRecord? {
        guard let id = puzzle.seriesID else { return nil }
        return try series(withID: id)
    }

    /// The puzzles in a series, oldest first.
    func puzzles(in series: SeriesRecord) throws -> [PuzzleRecord] {
        let id: UUID? = series.id
        return try context.fetch(FetchDescriptor<PuzzleRecord>(predicate: #Predicate { $0.seriesID == id }))
            .sorted { $0.createdAt < $1.createdAt }
    }

    /// Saves a new series. The name is trimmed; it may not be empty or
    /// match another series' name, and the lists must have no `SeriesProblem`.
    @discardableResult
    func createSeries(named name: String, lists: [SeriesList] = []) throws -> SeriesRecord {
        let series = PuzzleSeries(name: name.trimmed, lists: lists)
        try check(series, replacing: nil)
        let record = SeriesRecord(title: series.name)
        record.listsData = try JSONEncoder().encode(series.lists)
        if SeriesSetupGuide.isReady(series) { record.isSetUp = true }
        context.insert(record)
        try saveOrRollBack()
        return record
    }

    /// Renames a series, with the same rules as `createSeries`.
    func renameSeries(_ record: SeriesRecord, to name: String) throws {
        var series = try record.series()
        try series.rename(to: name)
        try updateSeries(record, to: series)
    }

    /// Saves an edited series' name and lists. Throws a `SeriesProblem`
    /// and changes nothing when the value has one.
    func updateSeries(_ record: SeriesRecord, to series: PuzzleSeries) throws {
        try checkCanChange(record)
        try check(series, replacing: record)
        let data = try JSONEncoder().encode(series.lists)
        // As it was counts too, for one saved before this was stored.
        let wasReady = (try? record.series()).map(SeriesSetupGuide.isReady) ?? false
        if wasReady || SeriesSetupGuide.isReady(series) { record.isSetUp = true }
        record.title = series.name.trimmed
        record.listsData = data
        record.updatedAt = Date()
        try saveOrRollBack()
    }

    /// Takes back a series made for a puzzle that then couldn't be saved in
    /// it. Should a puzzle be in it after all, that stays, in no series.
    func discardNewSeries(_ record: SeriesRecord) throws {
        for puzzle in try puzzles(in: record) {
            puzzle.seriesID = nil
            puzzle.folderID = nil
        }
        context.delete(record)
        try saveOrRollBack()
    }

    /// Puts a saved puzzle in a series and adds its names to the series'
    /// lists (see `PuzzleSeries.merge`). A puzzle is in one series at a
    /// time. Calling this again for the same series adds names the puzzle
    /// has gained since, for example after its names were edited. In
    /// another series the puzzle is in no folder.
    func add(_ puzzle: PuzzleRecord, to series: SeriesRecord) throws {
        guard puzzle.kind == .logicGrid else {
            throw PuzzleStoreError(message: "This puzzle can't be added to a series.")
        }
        try checkCanMove(puzzle)
        let definition = try JSONDecoder().decode(GridDefinition.self, from: puzzle.definitionData)
        try merge(definition.categories, into: series)
        try markSetUp(seriesOf: puzzle)
        if puzzle.seriesID != series.id { puzzle.folderID = nil }
        puzzle.seriesID = series.id
        try saveOrRollBack()
    }

    /// Takes a puzzle out of its series. The series keeps the names it has.
    func removeFromSeries(_ puzzle: PuzzleRecord) throws {
        try checkCanMove(puzzle)
        try markSetUp(seriesOf: puzzle)
        puzzle.seriesID = nil
        puzzle.folderID = nil
        try saveOrRollBack()
    }

    /// Notes, without saving, that the series a puzzle is about to leave has had one.
    func markSetUp(seriesOf puzzle: PuzzleRecord) throws {
        try series(for: puzzle)?.isSetUp = true
    }

    /// Tells a puzzle's series that the puzzle's names were edited, so a
    /// corrected name is corrected in the series too (see
    /// `PuzzleSeries.takeRenames`). `old` holds the puzzle's categories
    /// before the edit; the record holds them after. Only names that
    /// changed reach the series. Does nothing for a puzzle in no series,
    /// or when another puzzle of the series can't be read, since what that
    /// puzzle uses is not known. Saved in one step.
    func namesChanged(in puzzle: PuzzleRecord, from old: [PuzzleCategory]) throws {
        guard let record = try series(for: puzzle) else { return }
        let decoder = JSONDecoder()
        let new = try decoder.decode(GridDefinition.self, from: puzzle.definitionData).categories
        var others: [[PuzzleCategory]] = []
        for other in try puzzles(in: record) where other.id != puzzle.id {
            guard let definition = try? decoder.decode(GridDefinition.self, from: other.definitionData) else {
                return
            }
            others.append(definition.categories)
        }
        var series = try record.series()
        let before = series
        series.takeRenames(from: old, to: new, otherPuzzles: others)
        guard series != before else { return }
        try checkCanChange(record)
        record.listsData = try JSONEncoder().encode(series.lists)
        record.updatedAt = Date()
        try saveOrRollBack()
    }

    /// Adds the names of a puzzle joining a series to its lists, without
    /// saving. Throws before changing anything when the series cannot be read.
    func merge(_ categories: [PuzzleCategory], into record: SeriesRecord) throws {
        var series = try record.series()
        let before = series
        series.merge(categories)
        if series != before { try checkCanChange(record) }
        record.isSetUp = true
        guard series != before else { return }
        record.listsData = try JSONEncoder().encode(series.lists)
        record.updatedAt = Date()
    }

    /// Throws the first thing that stops a series being saved, including
    /// another series (not `own`) with the same name. Two devices can each
    /// make one, so only a new name counts: with its own name a series can
    /// always be edited.
    private func check(_ series: PuzzleSeries, replacing own: SeriesRecord?) throws {
        if let problem = series.problem { throw problem }
        guard own?.title.nameKey != series.name.nameKey else { return }
        let taken = try allSeries().first { $0.id != own?.id && $0.title.nameKey == series.name.nameKey }
        if let taken { throw taken.archivedAt == nil ? SeriesProblem.duplicateSeriesName : .duplicateArchivedSeriesName }
    }
}
