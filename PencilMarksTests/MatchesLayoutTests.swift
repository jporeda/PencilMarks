// Tests for the table of matches: what it says with each category in the lead, and that every name shows whole.

import CoreGraphics
@testable import PencilMarks
import Testing

struct MatchesLeadTests {
    private let definition = BoardTest.definition(categories: 4, items: 4)

    /// Marks in no sensible order, and some that contradict each other.
    private func evaluation(_ seed: UInt64, help: Bool) -> GridEvaluation {
        var random = SeededRandom(seed: seed)
        var marks: [CellAddress: CellMark] = [:]
        for block in definition.blocks {
            for _ in 0..<3 {
                marks[block.address(rowItem: random.below(4), columnItem: random.below(4))] = .yes
            }
        }
        return GridInference.evaluate(definition: definition, marks: marks, help: HelpSettings(carryMatches: help))
    }

    /// Every match is in a row, or in the list under the table, whichever category leads.
    @Test(arguments: 0..<30)
    func theTableSaysTheSameWhicheverCategoryLeads(seed: Int) {
        let evaluation = evaluation(UInt64(seed), help: seed.isMultiple(of: 2)), matches = Set(evaluation.matches)
        #expect(!matches.isEmpty)
        for lead in definition.categories.indices {
            let table = ResultsSummary(definition: definition, evaluation: evaluation, lead: lead)
            let list = MatchesList(definition: definition, evaluation: evaluation, lead: lead)
            let shown = table.rows.flatMap { row -> [CellAddress] in
                let names = [ItemRef(category: lead, item: row.id)] + row.cells.compactMap { cell in
                    cell.square.map { $0.a.category == lead ? $0.b : $0.a }
                }
                return names.indices.flatMap { first in names[(first + 1)...].map { CellAddress(names[first], $0) } }
            }
            #expect(matches.subtracting(shown) == Set(list.notPlaced), "lead \(lead)")
            #expect(list.ownCount + list.helpCount == matches.count)
        }
    }

    @Test func theOthersFollowInThePuzzlesOrder() {
        let names = definition.categories.map(\.name)
        for lead in names.indices {
            let table = ResultsSummary(definition: definition, evaluation: GridEvaluation(), lead: lead)
            #expect(table.rowTitle == names[lead])
            #expect(table.rows.map(\.name) == definition.categories[lead].items)
            #expect(table.rows[0].cells.map(\.category) == names.indices.filter { $0 != lead }.map { names[$0] })
            // An empty place goes to the section of its two categories.
            for (category, cell) in zip(names.indices.filter { $0 != lead }, table.rows[0].cells) {
                #expect(cell.section.map { Set([$0.rowCategory, $0.columnCategory]) } == [lead, category])
            }
        }
    }
}

struct MatchesLayoutTests {
    /// The room for the table on the page: an iPhone's width less the margins, and its height less the title bar's
    /// place, the heading, the line over the table and the row under it.
    private static let rooms = [CGSize(width: 359, height: 470), CGSize(width: 374, height: 590), CGSize(width: 424, height: 700)]
    /// 20 letters in one, two, three and four words.
    private static let longNames = ["Wintergardenersclubs", "Alexandra Montgomery", "The Old Watermill Inn", "The Red Fox and Hound"]

    private func layout(_ names: [String], categories: Int, items: Int, room: CGSize) -> (MatchesLayout, [[String]]) {
        let definition = GridDefinition(categories: (0..<categories).map { category in
            PuzzleCategory(name: "Category", items: (0..<items).map { names[($0 + category) % names.count] })
        })
        let columns = ResultsSummary(definition: definition, evaluation: GridEvaluation()).columns
        return (MatchesLayout(columns, room: room), columns)
    }

    /// No name is cut off or broken inside a word, and none needs a fourth line.
    private func checkEveryNameIsWhole(_ layout: MatchesLayout, _ columns: [[String]], _ comment: Comment) {
        let text = MatchesFont.measurer(size: layout.letters, isNarrow: layout.isNarrow)
        for (index, column) in columns.enumerated() {
            for (row, name) in column.enumerated() {
                let lines = layout.lines(of: name, column: index).split(separator: "\n").map(String.init)
                #expect(lines.joined(separator: " ") == name, comment)
                #expect(lines.count <= MatchesLayout.mostLines, comment)
                let widest = lines.map { BoardTextFitting.singleLineWidth(of: $0, text: text) }.max() ?? 0
                #expect(widest <= layout.columns[index] - MatchesLayout.beside * 2, comment)
                #expect(CGFloat(lines.count) * text.lineHeight <= (row == 0 ? layout.head : layout.row), comment)
            }
        }
    }

    @Test(arguments: GridDefinition.categoryCountRange, GridDefinition.itemCountRange)
    func everyNameShowsWholeAndShortOnesNeverSlide(categories: Int, items: Int) {
        let short = ["Ada", "Ben", "Cy", "Dot", "Library", "Kitchen", "Lantern", "Plum"]
        for room in Self.rooms {
            for names in [short] + Self.longNames.map({ [$0, "Ada", "Blue Arrow"] }) {
                let (layout, columns) = layout(names, categories: categories, items: items, room: room)
                let comment: Comment = "\(names[0]), \(categories) by \(items), \(room.width) wide: \(layout)"
                checkEveryNameIsWhole(layout, columns, comment)
                #expect(layout.letters >= MatchesLayout.least && layout.row >= MatchesLayout.leastRow, comment)
                #expect(layout.slides || abs(layout.width - room.width) < 0.1, comment)
                // It fills the room, without scrolling down.
                #expect(abs(layout.height - room.height) < 0.1, comment)
                if names == short {
                    #expect(!layout.slides && layout.letters >= 12, comment)
                }
            }
        }
    }

    /// Only a word that is wider than its column at the smallest letters makes the columns slide.
    @Test func theLargestPuzzleSlidesOnlyForAWordThatDoesNotFit() {
        for room in Self.rooms {
            #expect(layout([Self.longNames[0]], categories: 6, items: 8, room: room).0.slides)
            #expect(!layout(BoardTest.weekend.categories[5].items, categories: 6, items: 8, room: room).0.slides)
            let (sliding, _) = layout([Self.longNames[0]], categories: 6, items: 8, room: room)
            #expect(sliding.columns[0] + (sliding.columns.dropFirst().max() ?? 0) <= room.width, "a whole column beside the names")
        }
    }

    @Test func fewShortNamesGetTheLargestLetters() {
        let (layout, _) = layout(["Ada", "Ben", "Cy"], categories: 3, items: 3, room: Self.rooms[0])
        #expect(layout.letters == MatchesLayout.largest && !layout.isNarrow)
    }
}
