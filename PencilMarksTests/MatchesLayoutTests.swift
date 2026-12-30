// Tests for the table of matches: what it says with each category in the lead, and that every name shows whole.

import CoreGraphics
@testable import PencilMarks
import Testing

struct MatchesLeadTests {
    private let definition = BoardTest.definition(categories: 4, items: 4)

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
    /// place, two rows of buttons over the table and the row under it.
    private static let rooms = [CGSize(width: 359, height: 420), CGSize(width: 374, height: 560), CGSize(width: 424, height: 680)]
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
        for name in Set(columns.joined()) {
            let text = MatchesFont.measurer(size: layout.letters(of: name), isNarrow: layout.isNarrow)
            let lines = layout.lines(of: name).split(separator: "\n").map(String.init)
            #expect(lines.joined(separator: " ") == name, comment)
            #expect(lines.count <= MatchesLayout.mostLines, comment)
            let widest = lines.map { BoardTextFitting.singleLineWidth(of: $0, text: text) }.max() ?? 0
            #expect(widest <= layout.place.width - MatchesLayout.beside * 2, comment)
            #expect(CGFloat(lines.count) * text.lineHeight <= layout.place.height, comment)
        }
    }

    @Test(arguments: GridDefinition.categoryCountRange, GridDefinition.itemCountRange)
    func everyNameShowsWholeInPlacesOfOneSize(categories: Int, items: Int) {
        let short = ["Ada", "Ben", "Cy", "Dot", "Library", "Kitchen", "Lantern", "Plum"]
        for room in Self.rooms {
            for names in [short] + Self.longNames.map({ [$0, "Ada", "Blue Arrow"] }) {
                let (layout, columns) = layout(names, categories: categories, items: items, room: room)
                let comment: Comment = "\(names[0]), \(categories) by \(items), \(room.width) wide: \(layout)"
                checkEveryNameIsWhole(layout, columns, comment)
                #expect(layout.columnCount == categories && layout.rowCount == items + 1, comment)
                #expect(layout.letters >= MatchesLayout.least && layout.place.height >= MatchesLayout.leastRow, comment)
                #expect(layout.slides || abs(layout.width - room.width) < 0.1, comment)
                // It fills the room, without scrolling down.
                #expect(abs(layout.height - room.height) < 0.1, comment)
                if names == short {
                    #expect(!layout.slides && layout.letters >= 12, comment)
                    #expect(short.allSatisfy { layout.letters(of: $0) == layout.letters }, comment)
                }
            }
        }
    }

    /// Only a word that doesn't fit at the smallest letters makes the columns slide.
    @Test func theLargestPuzzleSlidesOnlyForAWordThatDoesNotFit() {
        for room in Self.rooms {
            let (sliding, _) = layout([Self.longNames[0]], categories: 6, items: 8, room: room)
            #expect(sliding.slides && sliding.place.width * 2 <= room.width, "a whole column beside the names")
            let columns = BoardTest.weekend.categories.map { [$0.name] + $0.items }
            let weekend = MatchesLayout(columns, room: room)
            #expect(!weekend.slides, "\(weekend)")
            checkEveryNameIsWhole(weekend, columns, "\(weekend)")
        }
    }

    @Test func fewShortNamesGetTheLargestLetters() {
        let (layout, _) = layout(["Ada", "Ben", "Cy"], categories: 3, items: 3, room: Self.rooms[2])
        #expect(layout.letters == MatchesLayout.largest && !layout.isNarrow)
    }

    // MARK: The buttons over it

    @Test func theCategoriesAreInRowsOfThreeAtMost() {
        #expect(GridDefinition.categoryCountRange.map { CategoryButtonsLayout.rows(of: $0).map(\.count) } == [[3], [2, 2], [3, 2], [3, 3]])
        #expect(CategoryButtonsLayout.rows(of: 5) == [0..<3, 3..<5])
    }

    @Test(arguments: GridDefinition.categoryCountRange)
    func everyCategoryOfTwentyLettersShowsWholeOnItsButton(count: Int) {
        for name in Self.longNames {
            for width in Self.rooms.map(\.width) {
                let layout = CategoryButtonsLayout(Array(repeating: name, count: count), width: width)
                let text = MatchesFont.measurer(size: layout.letters, isNarrow: layout.isNarrow)
                let most = CGFloat(layout.rows[0].count), inside = (width - CategoryButtonsLayout.gap * (most - 1)) / most - CategoryButtonsLayout.beside * 2
                #expect(BoardTextFitting.minimalWidth(for: [name], lines: MatchesLayout.mostLines, text: text) <= inside, "\(name) \(count) \(width) \(layout)")
            }
        }
        #expect(CategoryButtonsLayout(Array(repeating: "Rooms", count: count), width: 359).letters == CategoryButtonsLayout.largest)
    }
}
