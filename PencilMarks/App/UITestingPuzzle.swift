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

    struct Category: Decodable {
        var name: String
        var items: [String]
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
        let record = try store.createGridPuzzle(from: draft, in: series.map { try store.createSeries(named: $0) },
                                                made: isMade == true ? clues.compactMap(clue) : [])
        let session = try GridPuzzleSession(record: record, context: context)
        session.slide(over: (crosses ?? []).compactMap(square))
        for match in (matches ?? []).compactMap(square) {
            session.choose(.match)
            session.tap(match)
        }
        for number in done ?? [] { session.setClueState(.done, id: session.clues[number - 1].id) }
        for number in partlyDone ?? [] { session.setClueState(.partlyDone, id: session.clues[number - 1].id) }
        if let reading { session.read(session.clues[reading - 1].id) }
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
