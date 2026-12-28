// What an open puzzle writes to its record. Only the parts that differ from
// what is there are encoded, so a mark doesn't write the names and clues too.

import Foundation

/// The parts of a puzzle that count as work on it. Where the person is
/// (`PuzzlePlace`) isn't one of them.
struct PuzzleParts: Hashable {
    var definition: GridDefinition
    var work: GridWork
    var help: HelpSettings
    var clues: [Clue]
    var itemEdits: PuzzleItemEdits
    var title: String
    var notes: String
    var isFinished: Bool

    /// Writes the parts that differ from `old`, which is what the record holds.
    @MainActor
    func write(to record: PuzzleRecord, over old: PuzzleParts) throws {
        let encoder = JSONEncoder()
        if definition != old.definition { record.definitionData = try encoder.encode(definition) }
        if work != old.work { record.workData = try encoder.encode(work) }
        if help != old.help { record.helpData = try encoder.encode(help) }
        if clues != old.clues { record.cluesData = try encoder.encode(clues) }
        if itemEdits != old.itemEdits { record.itemEditsData = itemEdits.isEmpty ? nil : try encoder.encode(itemEdits) }
        if title != old.title { record.title = title }
        if notes != old.notes { record.notes = notes }
        if isFinished != old.isFinished { record.isFinished = isFinished }
    }
}

/// The same as the record holds it: to notice what another device changed.
/// Each part is looked at, since iCloud can bring one field of a record
/// without its `updatedAt`. Then the next change here would write over it.
struct StoredPuzzleParts: Hashable {
    private let encoded: [Data?]
    private let title: String
    private let notes: String
    private let isFinished: Bool
    private let updatedAt: Date

    init(_ record: PuzzleRecord) {
        encoded = [record.definitionData, record.workData, record.helpData, record.cluesData, record.itemEditsData]
        title = record.title
        notes = record.notes
        isFinished = record.isFinished
        updatedAt = record.updatedAt
    }
}
