// Tests for the core grid rules: marking, undo and redo, and what each kind of help adds.

import Foundation
import Testing
@testable import PencilMarks

private let definition = GridDefinition(categories: [
    PuzzleCategory(name: "A", items: ["a0", "a1", "a2"]),
    PuzzleCategory(name: "B", items: ["b0", "b1", "b2"]),
    PuzzleCategory(name: "C", items: ["c0", "c1", "c2"])
])

private func cell(_ ca: Int, _ ia: Int, _ cb: Int, _ ib: Int) -> CellAddress {
    CellAddress(ItemRef(category: ca, item: ia), ItemRef(category: cb, item: ib))
}

struct GridRulesTests {
    @Test func addressIsTheSameInEitherOrder() {
        #expect(cell(0, 1, 2, 0) == cell(2, 0, 0, 1))
    }

    @Test func staircaseHasEveryPairingOnce() {
        let four = GridDefinition(categories: (0..<4).map { PuzzleCategory(name: "\($0)", items: ["x", "y", "z"]) })
        #expect(four.rowCategories == [0, 3, 2])
        #expect(four.columnCategories == [1, 2, 3])
        let pairs = Set(four.blocks.map { Set([$0.rowCategory, $0.columnCategory]) })
        #expect(four.blocks.count == 6)
        #expect(pairs.count == 6)
    }

    @Test func tappingCyclesBlankCrossDotBlank() {
        var work = GridWork()
        let square = cell(0, 0, 1, 0)
        work.cycleMark(at: square)
        #expect(work.mark(at: square) == .no)
        work.cycleMark(at: square)
        #expect(work.mark(at: square) == .yes)
        work.cycleMark(at: square)
        #expect(work.mark(at: square) == .blank)
        #expect(work.marks.isEmpty)
    }

    @Test func undoAndRedoWalkTheHistory() {
        var work = GridWork()
        let square = cell(0, 0, 1, 0)
        work.cycleMark(at: square)
        work.cycleMark(at: square)
        work.undo()
        #expect(work.mark(at: square) == .no)
        work.undo()
        #expect(work.mark(at: square) == .blank)
        #expect(!work.canUndo)
        work.redo()
        work.redo()
        #expect(work.mark(at: square) == .yes)
        work.undo()
        work.setMark(.blank, at: square)
        #expect(!work.canRedo)
    }

    @Test func withNoHelpNothingIsAdded() {
        let marks = [cell(0, 0, 1, 0): CellMark.yes, cell(0, 0, 1, 1): .yes]
        let result = GridInference.evaluate(definition: definition, marks: marks, help: .none)
        #expect(result.cells.count == 2)
        #expect(result.conflicts.isEmpty)
    }

    @Test func fillCrossesCrossesOutRowAndColumnOnly() {
        let result = GridInference.evaluate(definition: definition, marks: [cell(0, 0, 1, 0): .yes],
                                            help: HelpSettings(fillCrosses: true))
        #expect(result.cells.count == 5)
        #expect(result.mark(at: cell(0, 0, 1, 1)) == EffectiveMark(mark: .no, isFromHelp: true))
        #expect(result.mark(at: cell(0, 2, 1, 0)) == EffectiveMark(mark: .no, isFromHelp: true))
        #expect(result.mark(at: cell(0, 1, 1, 1)) == .blank)
        #expect(result.mark(at: cell(0, 0, 2, 0)) == .blank)
    }

    @Test func helpNeverReplacesAPersonsMark() {
        let marks = [cell(0, 0, 1, 0): CellMark.yes, cell(0, 0, 1, 1): .yes]
        let result = GridInference.evaluate(definition: definition, marks: marks,
                                            help: HelpSettings(fillCrosses: true))
        #expect(result.mark(at: cell(0, 0, 1, 1)) == EffectiveMark(mark: .yes, isFromHelp: false))
    }

    @Test func flagMistakesFlagsTwoDotsInALine() {
        let marks = [cell(0, 0, 1, 0): CellMark.yes, cell(0, 0, 1, 1): .yes]
        let result = GridInference.evaluate(definition: definition, marks: marks,
                                            help: HelpSettings(flagMistakes: true))
        #expect(result.conflicts == [cell(0, 0, 1, 0), cell(0, 0, 1, 1)])
    }

    @Test func flagMistakesFlagsALineOfAllCrosses() {
        let marks = [cell(0, 0, 1, 0): CellMark.no, cell(0, 0, 1, 1): .no, cell(0, 0, 1, 2): .no]
        let result = GridInference.evaluate(definition: definition, marks: marks,
                                            help: HelpSettings(flagMistakes: true))
        #expect(result.conflicts == Set(marks.keys))
    }

    @Test func carryMatchesCopiesDotsAndCrossesAcross() {
        let marks = [cell(0, 0, 1, 0): CellMark.yes, cell(1, 0, 2, 1): .yes, cell(0, 0, 2, 2): .no]
        let result = GridInference.evaluate(definition: definition, marks: marks,
                                            help: HelpSettings(carryMatches: true))
        #expect(result.mark(at: cell(0, 0, 2, 1)) == EffectiveMark(mark: .yes, isFromHelp: true))
        #expect(result.mark(at: cell(1, 0, 2, 2)) == EffectiveMark(mark: .no, isFromHelp: true))
    }

    @Test func carriedContradictionIsFlaggedOnlyWithCarryOn() {
        let marks = [cell(0, 0, 1, 0): CellMark.yes, cell(0, 0, 2, 0): .yes, cell(1, 0, 2, 0): .no]
        let direct = GridInference.evaluate(definition: definition, marks: marks,
                                            help: HelpSettings(flagMistakes: true))
        #expect(direct.conflicts.isEmpty)
        let carried = GridInference.evaluate(definition: definition, marks: marks,
                                             help: HelpSettings(flagMistakes: true, carryMatches: true))
        #expect(carried.conflicts.contains(cell(1, 0, 2, 0)))
    }

    @Test func gridIsFilledWhenEveryLineHasOneDot() {
        var marks: [CellAddress: CellMark] = [:]
        for first in 0..<3 {
            for second in (first + 1)..<3 {
                for item in 0..<3 { marks[cell(first, item, second, item)] = .yes }
            }
        }
        let result = GridInference.evaluate(definition: definition, marks: marks, help: .none)
        #expect(result.isFilled)
        #expect(result.match(for: ItemRef(category: 0, item: 1), inCategory: 2, itemCount: 3) == 1)
        marks[cell(0, 0, 1, 0)] = nil
        #expect(!GridInference.evaluate(definition: definition, marks: marks, help: .none).isFilled)
    }

    @Test func clueTextSplitsOnNumbers() {
        let text = "1. Ada was not in\nthe garden.\n2) Ben arrived at dusk.\n(3) The cook lied."
        #expect(ClueTextParser.clues(from: text) == [
            "Ada was not in the garden.", "Ben arrived at dusk.", "The cook lied."
        ])
        #expect(ClueTextParser.clues(from: "One\n\nTwo") == ["One", "Two"])
    }

    @Test func draftProblemsAreReported() {
        var draft = PuzzleDraft.blank(categoryCount: 3, itemCount: 3)
        #expect(draft.problems.contains(.missingTitle))
        #expect(draft.problems.contains(.unnamedCategory(0)))
        draft.title = "T"
        for index in draft.categories.indices {
            draft.categories[index].name = "C\(index)"
            draft.categories[index].items = ["x", "y", "z"]
        }
        #expect(draft.problems.isEmpty)
        draft.categories[1].items[2] = "X "
        #expect(draft.problems == [.duplicateItem(category: 1)])
        draft.resize(categoryCount: 4, itemCount: 4)
        #expect(draft.categories.count == 4)
        #expect(draft.categories[0].items == ["x", "y", "z", ""])
    }
}
