// What the three kinds of help may and may not do, in every combination.

import Foundation
import Testing
@testable import PencilMarks

private let cell = TestGrid.cell
private let four = TestGrid.definition(categories: 4, items: 4)

/// A random true answer: item `i` of category 0 goes with `owner[c][i]` of category `c`.
private struct Truth {
    let owner: [[Int]]

    init(using random: inout SeededGenerator) {
        owner = [Array(0..<4)] + (1..<4).map { _ in Array(0..<4).shuffled(using: &random) }
    }

    func mark(at address: CellAddress) -> CellMark {
        owner[address.a.category].firstIndex(of: address.a.item)
            == owner[address.b.category].firstIndex(of: address.b.item) ? .yes : .no
    }

    /// Some of the true marks, as a person part way through would have.
    func someMarks(using random: inout SeededGenerator) -> [CellAddress: CellMark] {
        var marks: [CellAddress: CellMark] = [:]
        for address in TestGrid.allCells(categories: 4, items: 4) where Int.random(in: 0..<4, using: &random) == 0 {
            marks[address] = mark(at: address)
        }
        return marks
    }
}

/// Marks with no regard to sense, including explicit blanks.
private func nonsense(using random: inout SeededGenerator) -> [CellAddress: CellMark] {
    var marks: [CellAddress: CellMark] = [:]
    for address in TestGrid.allCells(categories: 4, items: 4) where Bool.random(using: &random) {
        marks[address] = [CellMark.blank, .no, .no, .yes].randomElement(using: &random)!
    }
    return marks
}

struct GridInferenceHelpTests {
    @Test(arguments: everyHelpSetting)
    func helpKeepsThePersonsMarksWhateverTheySay(help: HelpSettings) {
        var random = SeededGenerator(seed: 1)
        for _ in 0..<40 {
            let marks = nonsense(using: &random)
            let own = marks.filter { $0.value != .blank }
            let result = GridInference.evaluate(definition: four, marks: marks, help: help)
            let fromPerson = result.cells.filter { !$0.value.isFromHelp }
            #expect(fromPerson.mapValues(\.mark) == own)
            #expect(result.cells.values.allSatisfy { $0.mark != .blank })
            if !help.fillCrosses && !help.carryMatches { #expect(result.cells.count == own.count) }
            if !help.flagMistakes { #expect(result.conflicts.isEmpty) }
        }
    }

    /// Help added from correct marks must itself be correct, and never a mistake.
    @Test(arguments: everyHelpSetting)
    func helpFromCorrectMarksIsCorrect(help: HelpSettings) {
        var random = SeededGenerator(seed: 2)
        var helped = 0
        for _ in 0..<40 {
            let truth = Truth(using: &random)
            let marks = truth.someMarks(using: &random)
            let result = GridInference.evaluate(definition: four, marks: marks, help: help)
            #expect(result.cells.allSatisfy { $0.value.mark == truth.mark(at: $0.key) })
            #expect(result.conflicts.isEmpty)
            helped += result.cells.count - marks.count
        }
        #expect((helped > 0) == (help.fillCrosses || help.carryMatches))
    }

    @Test(arguments: everyHelpSetting)
    func theOrderMarksWereMadeInDoesNotMatter(help: HelpSettings) {
        var random = SeededGenerator(seed: 3)
        for _ in 0..<20 {
            let truth = Truth(using: &random)
            let marks = Array(truth.someMarks(using: &random))
            let results = [marks, marks.reversed(), marks.shuffled(using: &random)].map { order in
                var work = GridWork()
                for (address, mark) in order { work.setMark(mark, at: address) }
                return GridInference.evaluate(definition: four, marks: work.marks, help: help)
            }
            for other in results.dropFirst() {
                #expect(other.cells == results[0].cells)
                #expect(other.conflicts == results[0].conflicts)
                #expect(other.isFilled == results[0].isFilled)
            }
        }
    }

    @Test(arguments: everyHelpSetting)
    func nothingMoreFollowsFromWhatHelpAdded(help: HelpSettings) {
        var random = SeededGenerator(seed: 4)
        for _ in 0..<20 {
            let marks = Truth(using: &random).someMarks(using: &random)
            let once = GridInference.evaluate(definition: four, marks: marks, help: help)
            let again = GridInference.evaluate(definition: four, marks: once.cells.mapValues(\.mark), help: help)
            #expect(Set(again.cells.keys) == Set(once.cells.keys))
        }
    }

    /// Two dots contradict through a carried match, so one blank square is
    /// told both "cross" and "dot". Which wins must not depend on which item
    /// is which. Today it follows Swift's hash order, which changes on every
    /// launch, so the same saved marks can look different after reopening.
    @Test func contradictionsAreFilledTheSameWayForEveryLabelling() {
        var winners: Set<CellMark> = []
        for a0 in 0..<4 {
            for a1 in 0..<4 where a1 != a0 {
                for b in 0..<4 {
                    for c in 0..<4 {
                        let marks: [CellAddress: CellMark] = [
                            cell(0, a0, 1, b): .yes, cell(1, b, 2, c): .yes, cell(0, a1, 2, c): .yes
                        ]
                        let result = GridInference.evaluate(
                            definition: four, marks: marks,
                            help: HelpSettings(fillCrosses: true, carryMatches: true))
                        winners.insert(result.mark(at: cell(0, a0, 2, c)).mark)
                    }
                }
            }
        }
        withKnownIssue("Help marks depend on hash order when the person's marks contradict") {
            #expect(winners.count == 1)
        }
    }

    @Test(arguments: everyHelpSetting)
    func twoDotsInARowAreKeptAndFlaggedOnlyWhenAsked(help: HelpSettings) {
        let pair = [cell(0, 0, 1, 0), cell(0, 0, 1, 1)]
        let marks: [CellAddress: CellMark] = [pair[0]: .yes, pair[1]: .yes]
        let result = GridInference.evaluate(definition: four, marks: marks, help: help)
        for address in pair {
            #expect(result.mark(at: address) == EffectiveMark(mark: .yes, isFromHelp: false))
            #expect(result.conflicts.contains(address) == help.flagMistakes)
        }
        #expect(result.match(for: ItemRef(category: 0, item: 0), inCategory: 1, itemCount: 4) == nil)
        #expect(!result.isFilled)
    }

    @Test func aRowCrossedOutByHelpIsFlagged() {
        // Dots in two columns cross out columns 0 and 1; the person crosses 2 and 3.
        let marks: [CellAddress: CellMark] = [
            cell(0, 0, 1, 0): .yes, cell(0, 1, 1, 1): .yes,
            cell(0, 2, 1, 2): .no, cell(0, 2, 1, 3): .no
        ]
        let help = HelpSettings(fillCrosses: true, flagMistakes: true)
        let result = GridInference.evaluate(definition: four, marks: marks, help: help)
        #expect(result.conflicts == Set((0..<4).map { cell(0, 2, 1, $0) }))
    }

    @Test(arguments: [4, 5, 6])
    func aChainOfDotsCarriesToEveryPair(categories: Int) {
        let grid = TestGrid.definition(categories: categories, items: 8)
        var marks: [CellAddress: CellMark] = [:]
        // Item i of each category with item 7 - i of the next, then back again.
        for link in 0..<(categories - 1) {
            for item in 0..<8 {
                let here = link.isMultiple(of: 2) ? item : 7 - item
                marks[cell(link, here, link + 1, 7 - here)] = .yes
            }
        }
        let result = GridInference.evaluate(definition: grid, marks: marks,
                                            help: HelpSettings(fillCrosses: true, carryMatches: true))
        let pairs = categories * (categories - 1) / 2
        #expect(result.cells.count == pairs * 64)
        #expect(result.cells.values.count(where: { $0.mark == .yes }) == pairs * 8)
        #expect(result.isFilled)
    }

    /// With carry as the only help, links several steps apart need matches
    /// that help itself added.
    @Test func carryAloneFollowsAChainToItsEnd() {
        var marks: [CellAddress: CellMark] = [:]
        for link in 0..<5 {
            for item in 0..<8 { marks[cell(link, item, link + 1, item)] = .yes }
        }
        let result = GridInference.evaluate(definition: TestGrid.definition(categories: 6, items: 8),
                                            marks: marks, help: HelpSettings(carryMatches: true))
        #expect(result.cells.count == 15 * 8)
        #expect(result.cells.allSatisfy { $0.key.a.item == $0.key.b.item && $0.value.mark == .yes })
    }

    @Test func aCrossAtTheEndOfAChainCarriesBackToTheStart() {
        let marks: [CellAddress: CellMark] = [
            cell(2, 1, 3, 1): .yes, cell(0, 0, 1, 0): .yes,
            cell(1, 0, 2, 1): .yes, cell(3, 1, 4, 2): .no
        ]
        let result = GridInference.evaluate(definition: TestGrid.definition(categories: 5, items: 4),
                                            marks: marks, help: HelpSettings(carryMatches: true))
        #expect(result.mark(at: cell(0, 0, 3, 1)) == EffectiveMark(mark: .yes, isFromHelp: true))
        for start in [cell(0, 0, 4, 2), cell(1, 0, 4, 2), cell(2, 1, 4, 2)] {
            #expect(result.mark(at: start) == EffectiveMark(mark: .no, isFromHelp: true))
        }
    }

    @Test func crossesAloneCarryNothing() {
        let marks: [CellAddress: CellMark] = [cell(0, 0, 1, 0): .no, cell(1, 0, 2, 0): .no]
        let result = GridInference.evaluate(definition: four, marks: marks, help: HelpSettings(carryMatches: true))
        #expect(result.cells.count == 2)
    }
}
