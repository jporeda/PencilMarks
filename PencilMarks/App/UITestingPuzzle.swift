// Puts one ready puzzle in the empty store the walk-through tests start
// with, since typing in a puzzle by hand would take most of a test. Debug
// builds only, and only for a store that is in memory.

#if DEBUG
import Foundation
import SwiftData

/// A puzzle a walk-through test asked for, as JSON in the environment.
struct UITestingPuzzle: Decodable {
    static let environmentKey = "UITESTING_PUZZLE"

    var title: String
    /// Puts the puzzle in a new series with this name, which gives its names icons.
    var series: String?
    /// The names of photos in that series, each of a drawn page. An empty one has no name.
    var photos: [String]?
    var categories: [Category]
    var clues: [String]
    /// Keeps the clues as data too, so the puzzle can be checked.
    var isMade: Bool?
    /// Marks to start with, as pairs of item names.
    var matches: [[String]]?
    var crosses: [[String]]?
    /// Clue numbers, counting from 1.
    var done: [Int]?
    var partlyDone: [Int]?
    var reading: Int?
    /// The names of the puzzle's folder, made if its series has none so called, and of its tags.
    var folder: String?
    var tags: [String]?
    var notes: String?
    /// Puts the puzzle itself in the Archive.
    var isArchived: Bool?
    /// More puzzles, saved after this one. A series of the same name is shared.
    var others: [UITestingPuzzle]?

    struct Category: Decodable {
        var name: String
        var items: [String]
        var properties: [Property]?
    }

    /// One property of a category, with its values by item.
    struct Property: Decodable {
        var name: String
        var values: [String: String]
    }

    /// Saves the puzzle the environment describes, if there is one.
    @MainActor
    static func addIfAsked(to container: ModelContainer) throws {
        guard let json = ProcessInfo.processInfo.environment[environmentKey] else { return }
        try JSONDecoder().decode(UITestingPuzzle.self, from: Data(json.utf8)).save(in: container.mainContext)
    }

    @MainActor
    private func save(in context: ModelContext) throws {
        let store = PuzzleStore(context: context)
        let draft = PuzzleDraft(title: title,
                                categories: categories.map { PuzzleCategory(name: $0.name, items: $0.items) },
                                clueTexts: clues)
        let owner = try series.map { name in try store.allSeries().first { $0.title == name } ?? store.createSeries(named: name) }
        let record = try store.createGridPuzzle(from: draft, in: owner, made: isMade == true ? clues.compactMap(clue) : [])
        if let series = try store.series(for: record) { try addProperties(to: series, in: store) }
        if let owner {
            for name in photos ?? [] {
                try store.renamePhoto(try store.addPhoto(UITestingPhotos.page(titled: name), toSeries: owner.id), to: name)
            }
        }
        let session = try GridPuzzleSession(record: record, context: context)
        session.slide(over: (crosses ?? []).compactMap(square))
        for match in (matches ?? []).compactMap(square) { session.tap(match, with: .match) }
        for number in done ?? [] { session.setClueState(.done, id: session.clues[number - 1].id) }
        for number in partlyDone ?? [] { session.setClueState(.partlyDone, id: session.clues[number - 1].id) }
        if let reading { session.read(session.clues[reading - 1].id) }
        if let notes { session.setNotes(notes) }
        try organize(record, in: store)
        for puzzle in others ?? [] { try puzzle.save(in: context) }
    }

    @MainActor
    private func organize(_ record: PuzzleRecord, in store: PuzzleStore) throws {
        let library = try store.libraryContents()
        if let folder, let owner = record.seriesID {
            let id = try library.folders(in: owner).first { $0.title == folder }?.id ?? store.makeFolder(named: folder, in: owner).id
            try store.movePuzzles([record.id], toFolder: id)
        }
        for tag in tags ?? [] {
            let id = try library.tags.first { $0.title == tag }?.id ?? store.makeTag(named: tag).id
            try store.setTag(id, isOn: true, for: [record.id])
        }
        if isArchived == true { try store.archive(.init(puzzles: [record.id])) }
    }

    @MainActor
    private func addProperties(to record: SeriesRecord, in store: PuzzleStore) throws {
        var series = try record.series()
        for category in categories {
            guard let list = series.list(named: category.name) else { continue }
            try series.editList(list.id) { list in
                for wanted in category.properties ?? [] {
                    let property = try list.addProperty(wanted.name)
                    for (item, value) in wanted.values { try list.setValue(value, of: property.id, for: item) }
                }
            }
        }
        try store.updateSeries(record, to: series)
    }

    private func item(_ name: String) -> ItemRef? {
        for (index, category) in categories.enumerated() {
            if let item = category.items.firstIndex(of: name) { return ItemRef(category: index, item: item) }
        }
        return nil
    }

    private func square(_ names: [String]) -> CellAddress? {
        guard names.count == 2, let first = item(names[0]), let second = item(names[1]) else { return nil }
        return CellAddress(first, second)
    }

    /// Reads "A goes with B.", "A goes with B or C.", "A does not go with B."
    /// and "No two of these go together: A, B and C."
    private func clue(_ text: String) -> GridClue? {
        let sentence = text.dropLast()
        if let list = sentence.split(separator: ": ").dropFirst().first {
            return .allDifferent(list.replacing(" and ", with: ", ").split(separator: ", ").compactMap { item(String($0)) })
        }
        let isDifferent = sentence.contains(" does not go with ")
        let halves = sentence.split(separator: isDifferent ? " does not go with " : " goes with ")
        guard halves.count == 2, let subject = item(String(halves[0])) else { return nil }
        let others = halves[1].split(separator: " or ").compactMap { item(String($0)) }
        switch others.count {
        case 1: return isDifferent ? .different(subject, others[0]) : .same(subject, others[0])
        case 2: return .either(subject: subject, others[0], others[1])
        default: return nil
        }
    }
}
#endif
