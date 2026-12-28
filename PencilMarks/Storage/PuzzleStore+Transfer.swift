// Exports puzzles and series to CSV files, and takes such files in.

import Foundation
import SwiftData

/// What an export can hold.
enum ExportChoice: Hashable, Sendable {
    /// The puzzles that are in no series.
    case randomPuzzles
    case series(UUID)
}

/// One file of an export, or one the person chose to import.
struct TransferFile: Hashable, Sendable {
    var name: String
    var data: Data
}

/// What importing some files will do. Nothing is saved until `PuzzleStore.save(_:)`.
struct ImportPlan: Sendable {
    /// One sentence about what happens to a series or the puzzles.
    struct Line: Hashable, Sendable {
        var title: String
        var detail: String
    }

    fileprivate(set) var lines: [Line] = []
    /// Each series the files change, with their rows for it.
    fileprivate var series: [(name: String, id: UUID?, rows: [SeriesCSVRow])] = []
    fileprivate var puzzles: [PuzzleCSVEntry] = []
    /// False when everything in the files is here already.
    fileprivate(set) var changesAnything = false
    /// Whether saving may take long enough for the person to notice.
    var isLarge: Bool { puzzles.count > 20 || series.contains { $0.rows.count > 500 } }
}

/// A copy of what a transfer needs from the store, to work on away from the main thread.
private struct LibraryCopy: Sendable {
    var series: [PuzzleSeries] = []
    var archivedSeries: Set<UUID> = []
    /// The names of series whose saved lists can't be read.
    var damagedSeries: [String] = []
    var puzzles: [SavedPuzzle] = []

    /// One puzzle as stored, not decoded yet.
    struct SavedPuzzle: Sendable {
        let series: String
        let title: String
        let notes: String
        let isFinished: Bool
        let definition: Data
        let clues: Data
        let statements: Data?
        let made: Data?
        let work: Data
        let help: Data

        init(_ record: PuzzleRecord, in series: String) {
            self.series = series
            title = record.title
            notes = record.notes
            isFinished = record.isFinished
            definition = record.definitionData
            clues = record.cluesData
            statements = record.statementsData
            made = record.madeCluesData
            work = record.workData
            help = record.helpData
        }

        func entry() throws -> PuzzleCSVEntry {
            let decoder = JSONDecoder()
            do {
                return PuzzleCSVEntry(series: series, title: title,
                                      categories: try decoder.decode(GridDefinition.self, from: definition).categories,
                                      clues: try Clue.list(clues: clues, statements: statements, decoder: decoder),
                                      made: made.flatMap { try? decoder.decode([MadeClue].self, from: $0) } ?? [],
                                      marks: try decoder.decode(GridWork.self, from: work).marks,
                                      help: try decoder.decode(HelpSettings.self, from: help),
                                      notes: notes, isFinished: isFinished)
            } catch {
                throw PuzzleStoreError(message: "“\(title)” couldn't be read.")
            }
        }
    }
}

extension PuzzleStore {
    // MARK: Export

    /// The puzzles that are in no saved series, oldest first, archived ones too.
    func loosePuzzles() throws -> [PuzzleRecord] {
        let saved = Set(try allSeries().map(\.id))
        return try context.fetch(FetchDescriptor<PuzzleRecord>())
            .filter { puzzle in puzzle.kind == .logicGrid && !(puzzle.seriesID.map(saved.contains) ?? false) }
            .sorted { $0.createdAt < $1.createdAt }
    }

    /// The files of an export: the puzzles, or a series' lists and, when it
    /// has any, its puzzles. Archived ones are included, so an export has
    /// everything. Folders and tags are not in the files.
    func export(_ choice: ExportChoice) async throws -> [TransferFile] {
        switch choice {
        case .randomPuzzles:
            let puzzles = try loosePuzzles().map { LibraryCopy.SavedPuzzle($0, in: "") }
            return try await Task.detached { [try Self.puzzleFile(named: "Random Puzzles", of: puzzles)] }.value
        case .series(let id):
            guard let record = try series(withID: id) else { throw SeriesProblem.notFound }
            let series = try record.series()
            let name = Self.fileName(series.name)
            let puzzles = try puzzles(in: record).filter { $0.kind == .logicGrid }.map { LibraryCopy.SavedPuzzle($0, in: series.name) }
            return try await Task.detached {
                [TransferFile(name: "\(name).csv", data: CSVText.data(SeriesCSV.table(of: series)))]
                    + (puzzles.isEmpty ? [] : [try Self.puzzleFile(named: "\(name) Puzzles", of: puzzles)])
            }.value
        }
    }

    private nonisolated static func puzzleFile(named name: String, of puzzles: [LibraryCopy.SavedPuzzle]) throws -> TransferFile {
        let entries = try puzzles.map { try $0.entry() }
        return TransferFile(name: "\(name).csv", data: CSVText.data(try PuzzleCSV.table(of: entries)))
    }

    /// A name without the characters a file's name can't have.
    private nonisolated static func fileName(_ name: String) -> String {
        let clean = name.components(separatedBy: CharacterSet(charactersIn: "/\\:?%*|\"<>").union(.controlCharacters))
            .joined(separator: "-").trimmed
        return clean.isEmpty || clean.hasPrefix(".") ? "Series\(clean)" : String(clean.prefix(80))
    }

    // MARK: Import

    /// Reads files and works out what they change. Throws, naming the file
    /// and row, when anything in them can't be used.
    func plan(for files: [TransferFile]) async throws -> ImportPlan {
        let records = try allSeries()
        let titles = Dictionary(records.map { ($0.id, $0.title) }, uniquingKeysWith: { first, _ in first })
        let library = LibraryCopy(
            series: records.compactMap { try? $0.series() },
            archivedSeries: Set(records.filter { $0.archivedAt != nil }.map(\.id)),
            damagedSeries: records.filter { (try? $0.series()) == nil }.map(\.title),
            puzzles: try context.fetch(FetchDescriptor<PuzzleRecord>()).map { record in
                LibraryCopy.SavedPuzzle(record, in: record.seriesID.flatMap { titles[$0] } ?? "")
            })
        return try await Task.detached { try Self.plan(for: files, into: library) }.value
    }

    private nonisolated static func plan(for files: [TransferFile], into library: LibraryCopy) throws -> ImportPlan {
        var rows: [SeriesCSVRow] = []
        var puzzles: [PuzzleCSVEntry] = []
        for file in files {
            guard let text = CSVText.text(of: file.data) else { throw CSVProblem("This is not a text file.", file: file.name) }
            let table = CSVText.rows(in: text)
            guard let header = table.first else { throw CSVProblem("The file is empty.", file: file.name) }
            do {
                if PuzzleCSV.isTable(header) {
                    puzzles += try PuzzleCSV.puzzles(in: table)
                } else if SeriesCSV.isTable(header) {
                    let own = (file.name as NSString).deletingPathExtension
                    rows += try SeriesCSV.rows(of: table).map { row in
                        var row = row
                        if row.series.isEmpty { row.series = own }
                        return row
                    }
                } else {
                    throw CSVProblem("The first row needs the columns Category and Item, or those of a puzzle export.")
                }
            } catch {
                throw CSVProblem(error.localizedDescription, file: file.name)
            }
        }
        var plan = ImportPlan()
        try planSeries(rows, puzzles: puzzles, into: library, in: &plan)
        try planPuzzles(puzzles, into: library, in: &plan)
        return plan
    }

    private nonisolated static func planSeries(_ rows: [SeriesCSVRow], puzzles: [PuzzleCSVEntry], into library: LibraryCopy,
                                               in plan: inout ImportPlan) throws {
        var names: [String] = []
        for name in rows.map(\.series) + puzzles.map(\.series)
        where !name.isEmpty && !names.contains(where: { $0.nameKey == name.nameKey }) { names.append(name) }
        for name in names {
            let found = library.series.first { $0.name.nameKey == name.nameKey }
            if found == nil, let damaged = library.damagedSeries.first(where: { $0.nameKey == name.nameKey }) {
                throw CSVProblem("The app can't read what is saved in \(damaged), so nothing can be added to it.")
            }
            var series = found ?? PuzzleSeries(name: name)
            let own = rows.filter { $0.series.nameKey == name.nameKey }
            let changes = try series.take(own)
            if let problem = series.problem { throw problem }
            if found == nil || changes != SeriesCSVChanges() { plan.changesAnything = true }
            plan.series.append((name, found?.id, own))
            let text = changes == SeriesCSVChanges() && found == nil ? "New series" : (found == nil ? "New series: " : "") + changes.text
            // An archived series is updated and stays archived.
            let isArchived = found.map { library.archivedSeries.contains($0.id) } ?? false
            plan.lines.append(.init(title: series.name, detail: text + (isArchived ? ". \(series.name) is in the Archive." : "")))
        }
    }

    /// A puzzle that is here already is left as it is, with its marks.
    private nonisolated static func planPuzzles(_ puzzles: [PuzzleCSVEntry], into library: LibraryCopy,
                                                in plan: inout ImportPlan) throws {
        guard !puzzles.isEmpty else { return }
        // One made by a newer version can't be read and can't be in the file.
        var here = library.puzzles.compactMap { try? $0.entry() }
        for puzzle in puzzles
        where !here.contains(where: { $0.series.nameKey == puzzle.series.nameKey && $0.isSamePuzzle(as: puzzle) }) {
            plan.puzzles.append(puzzle)
            here.append(puzzle)
        }
        if !plan.puzzles.isEmpty { plan.changesAnything = true }
        let known = puzzles.count - plan.puzzles.count
        let parts = [plan.puzzles.isEmpty ? nil : "\(plan.puzzles.count) new",
                     known == 0 ? nil : "\(known) already here, left as \(known == 1 ? "it is" : "they are")"]
        plan.lines.append(.init(title: "Puzzles", detail: parts.compactMap { $0 }.joined(separator: ", ")))
    }

    /// Saves everything in a plan in one step, or nothing when it fails. The
    /// files' rows go into each series as it is now, so what was added to one
    /// since the plan was made stays.
    func save(_ plan: ImportPlan) throws {
        do {
            let encoder = JSONEncoder()
            var records = try allSeries()
            var changed: [String: SeriesRecord] = [:]
            for change in plan.series {
                let found = records.first { $0.id == change.id } ?? records.first { $0.title.nameKey == change.name.nameKey }
                let record = found ?? SeriesRecord(title: change.name)
                try checkCanChange(record)
                if found == nil {
                    context.insert(record)
                    records.append(record)
                }
                var series = try record.series()
                _ = try series.take(change.rows)
                changed[change.name.nameKey] = record
                record.listsData = try encoder.encode(series.lists)
                record.updatedAt = Date()
                if SeriesSetupGuide.isReady(series) { record.isSetUp = true }
            }
            for puzzle in plan.puzzles {
                let series = puzzle.series.isEmpty ? nil : changed[puzzle.series.nameKey]
                let draft = PuzzleDraft(title: puzzle.title, categories: puzzle.categories, clueTexts: [])
                let record = try insertGridPuzzle(from: draft, in: series, made: [])
                try record.setClues(puzzle.clues)
                record.madeCluesData = try encoder.encode(puzzle.made)
                record.workData = try encoder.encode(GridWork(marks: puzzle.marks))
                record.helpData = try encoder.encode(puzzle.help)
                record.notes = puzzle.notes
                record.isFinished = puzzle.isFinished
            }
        } catch {
            context.rollback()
            throw error
        }
        try saveOrRollBack()
    }
}
