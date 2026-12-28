// Puzzles as a table: a few rows for each puzzle, one for every category,
// clue and mark, so it can be read in a spreadsheet and brought back whole.

import Foundation

/// Everything about one puzzle that a file keeps.
struct PuzzleCSVEntry: Hashable, Sendable {
    /// The name of the puzzle's series; empty when it is in none.
    var series = ""
    var title: String
    var categories: [PuzzleCategory]
    var clues: [Clue] = []
    /// The clues as data, for a puzzle the app made; empty for any other.
    var made: [MadeClue] = []
    var marks: [CellAddress: CellMark] = [:]
    var help = HelpSettings.none
    var notes = ""
    var isFinished = false

    /// Whether two puzzles are the same puzzle, however far each is worked on.
    func isSamePuzzle(as other: PuzzleCSVEntry) -> Bool {
        func names(_ entry: PuzzleCSVEntry) -> [[String]] { entry.categories.map { ([$0.name] + $0.items).map(\.nameKey) } }
        return title.nameKey == other.title.nameKey && names(self) == names(other)
            && clues.map(\.shownText.trimmed) == other.clues.map(\.shownText.trimmed)
    }
}

/// Writes puzzles as a table and reads them back.
enum PuzzleCSV {
    /// The columns before the details, of which a row has as many as it needs.
    static let columns = ["Series", "Number", "Puzzle", "Part"]

    /// What a row tells about its puzzle.
    private enum Part: String, CaseIterable {
        case category = "Category"
        case clue = "Clue"
        case statement = "Statement"
        /// A clue as the app made it, which lets the app check the marks.
        case clueData = "Clue data"
        case match = "Match"
        case cross = "Cross"
        case help = "Help"
        case notes = "Notes"
        case finished = "Finished"

        init?(cell: String) {
            guard let part = Self.allCases.first(where: { $0.rawValue.nameKey == cell.nameKey }) else { return nil }
            self = part
        }
    }

    private static var helpNames: [(name: String, path: WritableKeyPath<HelpSettings, Bool>)] {
        [("Fill crosses", \.fillCrosses), ("Flag mistakes", \.flagMistakes), ("Carry matches", \.carryMatches)]
    }

    // MARK: Writing

    static func table(of puzzles: [PuzzleCSVEntry]) throws -> [[String]] {
        let rows = try puzzles.enumerated().flatMap { index, puzzle in
            try details(of: puzzle).map { [puzzle.series, String(index + 1), puzzle.title] + $0 }
        }
        let width = max(rows.map(\.count).max() ?? 0, columns.count + 1)
        let header = columns + (1...(width - columns.count)).map { "Detail \($0)" }
        return [header] + rows.map { $0 + Array(repeating: "", count: width - $0.count) }
    }

    private static func details(of puzzle: PuzzleCSVEntry) throws -> [[String]] {
        var rows = puzzle.categories.map { [Part.category.rawValue, $0.name] + $0.items }
        let encoder = JSONEncoder()
        encoder.outputFormatting = .sortedKeys
        // A clue and its data share a number, as either can be there without the other.
        let numbers = Dictionary(puzzle.made.enumerated().map { ($1.id, String($0 + 1)) }, uniquingKeysWith: { first, _ in first })
        rows += puzzle.clues.map {
            $0.kind == .statement ? [Part.statement.rawValue, $0.text, $0.stateWord, $0.note]
                : [Part.clue.rawValue, $0.text, $0.state.word, $0.note, numbers[$0.id] ?? ""]
        }
        rows += try puzzle.made.enumerated().map { index, made in
            [Part.clueData.rawValue, made.text, String(index + 1), String(decoding: try encoder.encode(made.clue), as: UTF8.self)]
        }
        for square in puzzle.marks.keys.sorted() {
            guard let mark = puzzle.marks[square], mark != .blank else { continue }
            rows.append([(mark == .yes ? Part.match : .cross).rawValue] + [square.a, square.b].flatMap { ref in
                [puzzle.categories[ref.category].name, puzzle.categories[ref.category].items[ref.item]]
            })
        }
        let help = helpNames.filter { puzzle.help[keyPath: $0.path] }.map(\.name)
        if !help.isEmpty { rows.append([Part.help.rawValue] + help) }
        if !puzzle.notes.isEmpty { rows.append([Part.notes.rawValue, puzzle.notes]) }
        if puzzle.isFinished { rows.append([Part.finished.rawValue, "Yes"]) }
        return rows
    }

    // MARK: Reading

    static func isTable(_ header: CSVRow) -> Bool {
        header.cells.prefix(columns.count).map(\.nameKey) == columns.map(\.nameKey)
    }

    static func puzzles(in table: [CSVRow]) throws -> [PuzzleCSVEntry] {
        guard let header = table.first, isTable(header) else { throw CSVProblem("There are no Puzzle and Part columns.") }
        // Kept together by number and title, in case the rows were sorted.
        var order: [[String]] = []
        var groups: [[String]: [CSVRow]] = [:]
        for row in table.dropFirst() {
            let key = [row[0].nameKey, row[1], row[2].nameKey]
            if groups[key] == nil { order.append(key) }
            groups[key, default: []].append(row)
        }
        return try order.compactMap { groups[$0] }.map(puzzle)
    }

    private static func puzzle(from rows: [CSVRow]) throws -> PuzzleCSVEntry {
        var puzzle = PuzzleCSVEntry(series: rows[0][0], title: rows[0][2], categories: [])
        var clueNumbers: [String: Clue.ID] = [:]
        var data: [(number: String, text: String, clue: GridClue?)] = []
        var marks: [CSVRow] = []
        for row in rows {
            guard let part = Part(cell: row[3]) else {
                throw CSVProblem("“\(row[3])” is not a part of a puzzle.", row: row.number)
            }
            switch part {
            case .category:
                let items = (5..<max(row.cells.count, 5)).map { row[$0] }.filter { !$0.isEmpty }
                puzzle.categories.append(PuzzleCategory(name: row[4], items: items))
            case .clue:
                guard !row[4].isEmpty else { throw CSVProblem("The clue has no words.", row: row.number) }
                var clue = Clue(text: row[4], note: row[6])
                clue.state = [.done, .partlyDone].first { $0.word.nameKey == row[5].nameKey } ?? .notDone
                puzzle.clues.append(clue)
                if !row[7].isEmpty { clueNumbers[row[7]] = clue.id }
            case .statement:
                guard !row[4].isEmpty else { throw CSVProblem("The statement has no words.", row: row.number) }
                let truth = StatementTruth.allCases.first { $0.word.nameKey == row[5].nameKey } ?? .notMarked
                puzzle.clues.append(Clue(text: row[4], note: row[6], truth: truth))
            case .clueData:
                data.append((row[5], row[4], try? JSONDecoder().decode(GridClue.self, from: Data(row[6].utf8))))
            case .match, .cross: marks.append(row)
            case .help:
                for help in helpNames where (4..<max(row.cells.count, 4)).contains(where: { row[$0].nameKey == help.name.nameKey }) {
                    puzzle.help[keyPath: help.path] = true
                }
            case .notes: puzzle.notes = row[4]
            case .finished: puzzle.isFinished = row[4].nameKey == "yes"
            }
        }
        puzzle.clues = Clue.inOrder(puzzle.clues)
        try check(puzzle, row: rows[0].number)
        for row in marks { puzzle.marks[try square(in: row, of: puzzle)] = Part(cell: row[3]) == .match ? .yes : .no }
        puzzle.made = made(data, numbers: clueNumbers, in: puzzle)
        return puzzle
    }

    /// The made clues, or none when any of them can't be used: a check with some missing would be wrong.
    private static func made(_ data: [(number: String, text: String, clue: GridClue?)], numbers: [String: Clue.ID],
                             in puzzle: PuzzleCSVEntry) -> [MadeClue] {
        let shape = GridShape(categoryCount: puzzle.categories.count, itemCount: puzzle.categories.first?.items.count ?? 0)
        let made = data.compactMap { entry in
            entry.clue.flatMap { $0.isValid(in: shape) ? MadeClue(id: numbers[entry.number] ?? UUID(), clue: $0, text: entry.text) : nil }
        }
        return made.count == data.count ? made : []
    }

    private static func check(_ puzzle: PuzzleCSVEntry, row: Int) throws {
        let draft = PuzzleDraft(title: puzzle.title, categories: puzzle.categories, clueTexts: [])
        guard let problem = draft.problems.first else { return }
        let words = switch problem {
        case .missingTitle: "The puzzle has no name."
        case .tooFewCategories, .tooManyCategories:
            "“\(puzzle.title)” needs \(GridDefinition.categoryCountRange.lowerBound) to \(GridDefinition.categoryCountRange.upperBound) categories."
        case .itemCountOutOfRange:
            "“\(puzzle.title)” needs \(GridDefinition.itemCountRange.lowerBound) to \(GridDefinition.itemCountRange.upperBound) items in each category."
        case .unevenItemCounts: "The categories of “\(puzzle.title)” don't have the same number of items."
        case .unnamedCategory: "A category of “\(puzzle.title)” has no name."
        case .unnamedItem, .duplicateItem: "A category of “\(puzzle.title)” has the same item twice."
        }
        throw CSVProblem(words, row: row)
    }

    /// The square a mark's row names by two categories and items.
    private static func square(in row: CSVRow, of puzzle: PuzzleCSVEntry) throws -> CellAddress {
        func places(_ column: Int) -> [ItemRef] {
            puzzle.categories.enumerated().compactMap { index, category in
                guard category.name.nameKey == row[column].nameKey,
                      let item = category.items.firstIndex(where: { $0.nameKey == row[column + 1].nameKey }) else { return nil }
                return ItemRef(category: index, item: item)
            }
        }
        for first in places(4) {
            if let second = places(6).first(where: { $0.category != first.category }) { return CellAddress(first, second) }
        }
        throw CSVProblem("“\(row[5])” and “\(row[7])” are not a square of “\(puzzle.title)”.", row: row.number)
    }
}
