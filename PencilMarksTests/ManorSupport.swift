// "Manor 15", the made-up puzzle the puzzle screen was designed with: its
// clues as data and as words, and its grid at several moments. The grids
// and numbers come from the design, not from the app.

import Foundation
import SwiftData
import Testing
@testable import PencilMarks

enum Manor {
    static let definition = GridDefinition(categories: [
        PuzzleCategory(name: "People", items: ["Ada", "Ben", "Cy", "Dot", "Alexandra Montgomery"]),
        PuzzleCategory(name: "Rooms", items: ["Library", "Kitchen", "Attic", "Cellar", "Hall"]),
        PuzzleCategory(name: "Things", items: ["Map", "Key", "Lantern", "Teapot", "Bell"]),
        PuzzleCategory(name: "Cakes", items: ["Lemon", "Plum", "Cherry", "Ginger", "Walnut"])
    ])

    static let clues: [(text: String, clue: GridClue)] = [
        ("Cy goes with Lantern.", .same(ref(0, 2), ref(2, 2))),
        ("Lantern goes with Plum or Walnut.", .either(subject: ref(2, 2), ref(3, 1), ref(3, 4))),
        ("No two of these go together: Dot, Library and Cherry.", .allDifferent([ref(0, 3), ref(1, 0), ref(3, 2)])),
        ("Library goes with Bell or Lantern.", .either(subject: ref(1, 0), ref(2, 4), ref(2, 2))),
        ("Dot goes with Attic.", .same(ref(0, 3), ref(1, 2))),
        ("Ginger goes with Alexandra Montgomery or Ben.", .either(subject: ref(3, 3), ref(0, 4), ref(0, 1))),
        ("Ben goes with Cellar or Hall.", .either(subject: ref(0, 1), ref(1, 3), ref(1, 4))),
        ("Key does not go with Lemon.", .different(ref(2, 1), ref(3, 0))),
        ("Alexandra Montgomery goes with Teapot or Lantern.", .either(subject: ref(0, 4), ref(2, 3), ref(2, 2))),
        ("Hall goes with Walnut or Lemon.", .either(subject: ref(1, 4), ref(3, 4), ref(3, 0))),
        ("Kitchen does not go with Ginger.", .different(ref(1, 1), ref(3, 3))),
        ("Ada goes with Plum.", .same(ref(0, 0), ref(3, 1)))
    ]

    /// Every clue read; Hall and Walnut crossed by a slip.
    static let stuck = "..x../xxx../..x../xxOxx/..x..|..x../..x../xxOxx/..x../xxx.x|xOxxx/.x.../.x.x./.xxx./.x...|"
        + "...../....x/x...x/.x.../....x|.xx../...../..x../..x../.....|x..../x..../...../x..../....."
    /// Full, with Ben and Cy in each other's rooms.
    static let fullWrong = "Oxxxx/xxxxO/xxxOx/xxOxx/xOxxx|xxxxO/xOxxx/xxOxx/Oxxxx/xxxOx|xOxxx/xxxOx/xxxxO/Oxxxx/xxOxx|"
        + "xxOxx/Oxxxx/xOxxx/xxxxO/xxxOx|Oxxxx/xxxxO/xxxOx/xOxxx/xxOxx|xxOxx/xxxxO/xxxOx/xOxxx/Oxxxx"
    static let solved = "Oxxxx/xxxOx/xxxxO/xxOxx/xOxxx|xxxxO/xOxxx/xxOxx/Oxxxx/xxxOx|xOxxx/xxxOx/xxxxO/Oxxxx/xxOxx|"
        + "xxOxx/Oxxxx/xOxxx/xxxOx/xxxxO|Oxxxx/xxxxO/xxxOx/xOxxx/xxOxx|xxOxx/xxxOx/xxxxO/xOxxx/Oxxxx"

    /// The marks of a drawn grid: sections in the staircase's order, "O" a
    /// match, "x" a cross.
    static func marks(_ drawing: String) -> [CellAddress: CellMark] {
        let sections = [(0, 1), (0, 2), (0, 3), (3, 1), (3, 2), (2, 1)]
        var marks: [CellAddress: CellMark] = [:]
        for (section, rows) in zip(sections, drawing.split(separator: "|")) {
            for (row, line) in rows.split(separator: "/").enumerated() {
                for (column, mark) in line.enumerated() where mark != "." {
                    marks[TestGrid.cell(section.0, row, section.1, column)] = mark == "O" ? .yes : .no
                }
            }
        }
        return marks
    }

    static func section(_ row: Int, _ column: Int) -> GridBlock {
        GridBlock(rowCategory: row, columnCategory: column)
    }

    /// A check's input for a drawn grid, with every clue as made.
    static func input(_ drawing: String, help: HelpSettings = .none) -> CheckInput {
        let marks = marks(drawing)
        let list = clues.map { Clue(text: $0.text) }
        return CheckInput(definition: definition, marks: marks,
                          evaluation: GridInference.evaluate(definition: definition, marks: marks, help: help),
                          clues: list,
                          made: zip(list, clues).map { MadeClue(id: $0.id, clue: $1.clue, text: $1.text) })
    }
}

/// A saved puzzle and what it takes to open it again.
@MainActor
struct OpenPuzzle {
    /// Keeps every test's store open: a session must not outlive its store,
    /// and tests hold on to sessions only.
    private static var stores: [ModelContainer] = []

    let container: ModelContainer
    let record: PuzzleRecord
    let defaults: UserDefaults

    /// Manor 15, made by the app unless `isMade` is false.
    init(isMade: Bool = true, drawing: String = "") throws {
        container = try PuzzleStore.makeContainer(inMemory: true)
        Self.stores.append(container)
        let draft = PuzzleDraft(title: "Manor 15", categories: Manor.definition.categories,
                                clueTexts: Manor.clues.map(\.text))
        record = try PuzzleStore(context: container.mainContext)
            .createGridPuzzle(from: draft, made: isMade ? Manor.clues.map(\.clue) : [])
        defaults = try #require(UserDefaults(suiteName: "tests-\(UUID().uuidString)"))
        if !drawing.isEmpty {
            var work = GridWork()
            for (square, mark) in Manor.marks(drawing).sorted(by: { $0.key < $1.key }) { work.setMark(mark, at: square) }
            record.workData = try JSONEncoder().encode(work)
        }
    }

    func open(now: Date = Date()) throws -> GridPuzzleSession {
        try GridPuzzleSession(record: record, context: container.mainContext,
                              slideTip: SlideTip(defaults: defaults), now: { now })
    }
}
