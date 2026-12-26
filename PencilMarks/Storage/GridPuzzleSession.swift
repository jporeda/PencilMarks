// The open, in-memory form of one logic grid puzzle. Screens show what a
// session holds and change the puzzle only through its methods; every
// change is written back to the puzzle's `PuzzleRecord`.

import Foundation
import Observation
import SwiftData

/// One logic grid puzzle while it is open: its shape, the person's marks,
/// clues, notes and help settings, and what the grid shows as a result.
@MainActor
@Observable
final class GridPuzzleSession {
    private let record: PuzzleRecord
    private let context: ModelContext

    private(set) var definition: GridDefinition
    private(set) var title: String
    private(set) var work: GridWork
    private(set) var help: HelpSettings
    private(set) var clues: [Clue]
    private(set) var notes: String
    private(set) var isFinished: Bool
    /// What the grid shows: the person's marks with the switched-on help applied.
    private(set) var evaluation: GridEvaluation
    /// Why the most recent save failed, worded for the person. Nil when it worked.
    private(set) var saveError: String?

    /// Opens a saved logic grid puzzle. Throws when the record is not a
    /// logic grid or its stored data cannot be read.
    init(record: PuzzleRecord, context: ModelContext) throws {
        guard record.kind == .logicGrid else {
            throw PuzzleStoreError(message: "This puzzle was made by a newer version of Pencil Marks.")
        }
        let decoder = JSONDecoder()
        let loadedDefinition: GridDefinition
        let loadedWork: GridWork
        let loadedHelp: HelpSettings
        do {
            loadedDefinition = try decoder.decode(GridDefinition.self, from: record.definitionData)
            loadedWork = try decoder.decode(GridWork.self, from: record.workData)
            loadedHelp = try decoder.decode(HelpSettings.self, from: record.helpData)
            clues = try decoder.decode([Clue].self, from: record.cluesData)
        } catch {
            throw PuzzleStoreError(message: "This puzzle's saved data couldn't be read.")
        }
        self.record = record
        self.context = context
        definition = loadedDefinition
        work = loadedWork
        help = loadedHelp
        title = record.title
        notes = record.notes
        isFinished = record.isFinished
        evaluation = GridInference.evaluate(definition: loadedDefinition, marks: loadedWork.marks, help: loadedHelp)
    }

    // MARK: Grid

    var canUndo: Bool { work.canUndo }
    var canRedo: Bool { work.canRedo }

    /// The mark a square shows, with help applied.
    func mark(at address: CellAddress) -> EffectiveMark {
        evaluation.mark(at: address)
    }

    /// True when the square is flagged as a mistake.
    func isConflict(at address: CellAddress) -> Bool {
        evaluation.conflicts.contains(address)
    }

    /// Moves a square to the person's next mark: blank, cross, dot, blank.
    func cycleMark(at address: CellAddress) {
        work.cycleMark(at: address)
        gridChanged()
    }

    /// Sets the person's mark at a square.
    func setMark(_ mark: CellMark, at address: CellAddress) {
        work.setMark(mark, at: address)
        gridChanged()
    }

    func undo() {
        guard work.canUndo else { return }
        work.undo()
        gridChanged()
    }

    func redo() {
        guard work.canRedo else { return }
        work.redo()
        gridChanged()
    }

    /// Clears every mark and the undo history, and unticks every clue.
    /// Clue notes and the free-form notes are kept.
    func restart() {
        work.reset()
        for index in clues.indices {
            clues[index].isDone = false
            clues[index].isHighlighted = false
        }
        isFinished = false
        gridChanged()
    }

    func setHelp(_ newHelp: HelpSettings) {
        help = newHelp
        gridChanged()
    }

    // MARK: Clues and notes

    func setClueDone(_ isDone: Bool, id: Clue.ID) {
        updateClue(id) { $0.isDone = isDone }
    }

    func setClueHighlighted(_ isHighlighted: Bool, id: Clue.ID) {
        updateClue(id) { $0.isHighlighted = isHighlighted }
    }

    func setClueNote(_ note: String, id: Clue.ID) {
        updateClue(id) { $0.note = note }
    }

    func setClueText(_ text: String, id: Clue.ID) {
        updateClue(id) { $0.text = text }
    }

    /// Adds a clue at the end. Does nothing when the text is empty.
    func addClue(text: String) {
        guard !text.trimmed.isEmpty else { return }
        clues.append(Clue(text: text.trimmed))
        save()
    }

    func deleteClue(id: Clue.ID) {
        clues.removeAll { $0.id == id }
        save()
    }

    /// Moves clues within the list; the arguments are those of a SwiftUI list move.
    func moveClues(fromOffsets source: IndexSet, toOffset destination: Int) {
        let moving = source.map { clues[$0] }
        var remaining = clues
        for index in source.sorted(by: >) { remaining.remove(at: index) }
        let insertAt = destination - source.filter { $0 < destination }.count
        remaining.insert(contentsOf: moving, at: insertAt)
        clues = remaining
        save()
    }

    func setNotes(_ newNotes: String) {
        notes = newNotes
        save()
    }

    func setFinished(_ finished: Bool) {
        isFinished = finished
        save()
    }

    /// Renames the puzzle. Does nothing when the new title is empty.
    func rename(to newTitle: String) {
        guard !newTitle.trimmed.isEmpty else { return }
        title = newTitle.trimmed
        save()
    }

    /// Replaces the puzzle's name and its category and item names with
    /// those in an edited draft. The grid keeps its size, so every mark,
    /// clue and note stays as it is. Returns false, changing nothing, when
    /// the draft has problems or is a different size. When the puzzle is in
    /// a series, the series takes the changes in (`PuzzleStore.namesChanged`);
    /// if that fails the names still count as saved and `saveError` says so.
    @discardableResult
    func setNames(from draft: PuzzleDraft) -> Bool {
        guard let renamed = definition.renamed(from: draft) else { return false }
        let old = definition.categories
        definition = renamed
        title = draft.cleaned.title
        save()
        // The puzzle's own names are saved by now, so the edit stands. A
        // series that could not take the change is reported like any other
        // failed save, so the person can correct the name in the series.
        if saveError == nil {
            do {
                try PuzzleStore(context: context).namesChanged(in: record, from: old)
            } catch {
                saveError = "The puzzle's names were saved, but its series couldn't be updated. "
                    + "You can change the name in the series yourself. \(error.localizedDescription)"
            }
        }
        return true
    }

    // MARK: Saving

    private func updateClue(_ id: Clue.ID, _ change: (inout Clue) -> Void) {
        guard let index = clues.firstIndex(where: { $0.id == id }) else { return }
        change(&clues[index])
        save()
    }

    private func gridChanged() {
        evaluation = GridInference.evaluate(definition: definition, marks: work.marks, help: help)
        save()
    }

    private func save() {
        guard !record.isDeleted, record.modelContext != nil else {
            saveError = "This puzzle has been deleted, so your latest change wasn't saved."
            return
        }
        do {
            let encoder = JSONEncoder()
            record.definitionData = try encoder.encode(definition)
            record.workData = try encoder.encode(work)
            record.helpData = try encoder.encode(help)
            record.cluesData = try encoder.encode(clues)
            record.title = title
            record.notes = notes
            record.isFinished = isFinished
            record.updatedAt = Date()
            try context.save()
            saveError = nil
        } catch {
            saveError = "Your latest change couldn't be saved. \(error.localizedDescription)"
        }
    }
}
