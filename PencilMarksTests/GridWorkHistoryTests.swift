// Undo and redo over long runs, and history surviving encoding.

import Foundation
import Testing
@testable import PencilMarks

/// A plain list of earlier grids, to check `GridWork` against.
private struct Snapshots {
    var all: [[CellAddress: CellMark]] = [[:]]
    var index = 0
    var current: [CellAddress: CellMark] { all[index] }

    mutating func record(_ mark: CellMark, at address: CellAddress) {
        var next = current
        next[address] = mark == .blank ? nil : mark
        guard next != current else { return }
        all.removeSubrange((index + 1)...)
        all.append(next)
        index += 1
    }
}

struct GridWorkHistoryTests {
    private let squares = TestGrid.allCells(categories: 3, items: 3)

    @Test(arguments: [UInt64(1), 2, 3, 4, 5])
    func aLongRandomRunAlwaysReturnsToTheExactEarlierGrid(seed: UInt64) {
        var random = SeededGenerator(seed: seed)
        var work = GridWork()
        var model = Snapshots()
        for step in 0..<1_500 {
            let square = squares.randomElement(using: &random)!
            switch Int.random(in: 0..<10, using: &random) {
            case 0...2:
                work.cycleMark(at: square)
                model.record((model.current[square] ?? .blank).next, at: square)
            case 3...4:
                let mark = [CellMark.blank, .no, .yes].randomElement(using: &random)!
                work.setMark(mark, at: square)
                model.record(mark, at: square)
            case 5...7:
                work.undo()
                model.index = max(model.index - 1, 0)
            default:
                work.redo()
                model.index = min(model.index + 1, model.all.count - 1)
            }
            let agrees = work.marks == model.current
                && work.canUndo == (model.index > 0)
                && work.canRedo == (model.index < model.all.count - 1)
            #expect(agrees, "step \(step)")
            if !agrees { return }
        }
    }

    @Test func aNewMarkAfterUndoDropsRedoButARepeatedMarkDoesNot() {
        var work = GridWork()
        work.setMark(.yes, at: squares[0])
        work.setMark(.no, at: squares[1])
        work.undo()
        work.setMark(.yes, at: squares[0])
        #expect(work.canRedo)
        work.setMark(.no, at: squares[2])
        #expect(!work.canRedo)
        work.redo()
        #expect(work.mark(at: squares[1]) == .blank)
    }

    @Test func encodingKeepsMarksAndBothHistories() throws {
        var work = GridWork()
        for square in squares.prefix(6) { work.cycleMark(at: square) }
        work.cycleMark(at: squares[0])
        work.undo()
        work.undo()
        var copy = try JSONDecoder().decode(GridWork.self, from: JSONEncoder().encode(work))
        #expect(copy == work)
        #expect(copy.canUndo && copy.canRedo)
        copy.redo()
        copy.redo()
        #expect(copy.mark(at: squares[0]) == .yes)
        while copy.canUndo { copy.undo() }
        #expect(copy.marks.isEmpty)
        #expect(!copy.isUntouched)
        copy.reset()
        #expect(copy.isUntouched)
    }
}
