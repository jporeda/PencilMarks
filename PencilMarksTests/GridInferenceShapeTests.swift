// The smallest and largest grids, and the edges of "filled" and "match".

import Foundation
import Testing
@testable import PencilMarks

private let cell = TestGrid.cell

struct GridInferenceShapeTests {
    @Test(arguments: GridDefinition.categoryCountRange, GridDefinition.itemCountRange)
    func staircaseCoversEveryPairOnceAndTheAnswerFillsIt(categories: Int, items: Int) {
        let grid = TestGrid.definition(categories: categories, items: items)
        let pairs = categories * (categories - 1) / 2
        #expect(grid.blocks.count == pairs)
        #expect(Set(grid.blocks.map { Set([$0.rowCategory, $0.columnCategory]) }).count == pairs)
        #expect(grid.blocks.allSatisfy { $0.rowCategory != $0.columnCategory })
        let squares = grid.blocks.flatMap { block in
            (0..<items).flatMap { row in (0..<items).map { block.address(rowItem: row, columnItem: $0) } }
        }
        #expect(Set(squares) == Set(TestGrid.allCells(categories: categories, items: items)))
        #expect(squares.count == pairs * items * items)

        var marks: [CellAddress: CellMark] = [:]
        for address in squares where address.a.item == address.b.item { marks[address] = .yes }
        let full = GridInference.evaluate(definition: grid, marks: marks, help: .none)
        #expect(full.isFilled)
        #expect(full.match(for: ItemRef(category: categories - 1, item: items - 1),
                           inCategory: 0, itemCount: items) == items - 1)
        marks[cell(categories - 2, items - 1, categories - 1, items - 1)] = nil
        #expect(!GridInference.evaluate(definition: grid, marks: marks, help: .none).isFilled)
    }

    @Test func aSecondDotInALineMeansNotFilled() {
        let grid = TestGrid.definition(categories: 3, items: 3)
        var marks: [CellAddress: CellMark] = [:]
        for address in TestGrid.allCells(categories: 3, items: 3) where address.a.item == address.b.item {
            marks[address] = .yes
        }
        marks[cell(1, 0, 2, 2)] = .yes
        #expect(!GridInference.evaluate(definition: grid, marks: marks, help: .none).isFilled)
    }

    @Test func matchNeedsExactlyOneDotInAnotherCategory() {
        let grid = TestGrid.definition(categories: 3, items: 3)
        let item = ItemRef(category: 1, item: 0)
        func match(_ marks: [CellAddress: CellMark], in category: Int) -> Int? {
            GridInference.evaluate(definition: grid, marks: marks, help: .none)
                .match(for: item, inCategory: category, itemCount: 3)
        }
        #expect(match([:], in: 0) == nil)
        #expect(match([cell(0, 2, 1, 0): .no], in: 0) == nil)
        #expect(match([cell(0, 2, 1, 0): .yes], in: 0) == 2)
        #expect(match([cell(0, 2, 1, 0): .yes], in: 2) == nil)
        #expect(match([cell(0, 2, 1, 0): .yes], in: 1) == nil)
        #expect(match([cell(0, 2, 1, 0): .yes, cell(0, 1, 1, 0): .yes], in: 0) == nil)
    }

    @Test func emptyDefinitionIsNeitherFilledNorACrash() {
        let result = GridInference.evaluate(definition: GridDefinition(categories: []), marks: [:],
                                            help: HelpSettings(fillCrosses: true, flagMistakes: true,
                                                               carryMatches: true))
        #expect(!result.isFilled)
        #expect(result.cells.isEmpty && result.conflicts.isEmpty)
        #expect(GridDefinition(categories: []).blocks.isEmpty)
    }
}
