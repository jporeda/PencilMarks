// Undo as whole changes, and histories saved by the app's first versions.

import Foundation
import Testing
@testable import PencilMarks

private func cell(_ ca: Int, _ ia: Int, _ cb: Int, _ ib: Int) -> CellAddress { TestGrid.cell(ca, ia, cb, ib) }

struct UndoHistoryTests {
    /// Written out as the first versions saved it: one square per step.
    private let oldShape = """
    {"marks":[{"a":{"category":0,"item":0},"b":{"category":1,"item":0}},"yes",
              {"a":{"category":0,"item":1},"b":{"category":1,"item":0}},"no"],
     "undoStack":[{"address":{"a":{"category":0,"item":0},"b":{"category":1,"item":0}},"from":"blank","to":"no"},
                  {"address":{"a":{"category":0,"item":0},"b":{"category":1,"item":0}},"from":"no","to":"yes"},
                  {"address":{"a":{"category":0,"item":1},"b":{"category":1,"item":0}},"from":"blank","to":"no"}],
     "redoStack":[{"address":{"a":{"category":0,"item":2},"b":{"category":2,"item":1}},"from":"blank","to":"yes"}]}
    """

    @Test func aHistoryInTheOldShapeStillUndoesAndRedoes() throws {
        var work = try JSONDecoder().decode(GridWork.self, from: Data(oldShape.utf8))
        #expect(work.undoStack.count == 3)
        work.redo()
        #expect(work.mark(at: cell(0, 2, 2, 1)) == .yes)
        work.undo()
        work.undo()
        #expect(work.marks == [cell(0, 0, 1, 0): .yes])
        work.undo()
        #expect(work.marks == [cell(0, 0, 1, 0): .no])
        work.undo()
        #expect(work.marks.isEmpty && !work.canUndo)
        // Saved again it is in the new shape, and reads back the same.
        #expect(try JSONDecoder().decode(GridWork.self, from: JSONEncoder().encode(work)) == work)
        while work.canRedo { work.redo() }
        #expect(work.marks.count == 3)
    }

    @Test func aDamagedStepIsRefusedNotGuessed() {
        let damaged = oldShape.replacingOccurrences(of: "\"from\":\"no\"", with: "\"from\":\"dot\"")
        #expect(throws: DecodingError.self) { try JSONDecoder().decode(GridWork.self, from: Data(damaged.utf8)) }
    }

    @Test func joinedChangesGoBackTogetherEvenOverTheSameSquare() {
        let first = cell(0, 0, 1, 0), second = cell(0, 0, 1, 1)
        var work = GridWork()
        work.setMark(.yes, at: first)
        let before = work.marks
        work.setMark(.yes, at: second)
        work.setMarks(.blank, at: [first], as: .mark, joiningLast: true)
        work.setMarks(.no, at: [first, cell(0, 0, 1, 2)], as: .crossOut, joiningLast: true)
        #expect(work.undoStack.count == 2)
        #expect(work.undoStack[1].net.map(\.address) == [second, first, cell(0, 0, 1, 2)])
        let after = work.marks
        work.undo()
        #expect(work.marks == before)
        work.redo()
        #expect(work.marks == after)
    }

    /// What a version of the app adds to the saved form doesn't keep another from reading the rest.
    @Test func unknownPartsOfASavedPuzzleAreIgnored() throws {
        var work = GridWork()
        work.setMark(.yes, at: cell(0, 0, 1, 0))
        var saved = try #require(try JSONSerialization.jsonObject(with: JSONEncoder().encode(work)) as? [String: Any])
        saved["earlierUndo"] = Data([1, 0, 1]).base64EncodedString()
        #expect(try JSONDecoder().decode(GridWork.self, from: JSONSerialization.data(withJSONObject: saved)) == work)
    }

    @Test func settingSquaresThatAlreadyHaveTheMarkIsNoStep() {
        var work = GridWork()
        work.setMarks(.no, at: [cell(0, 0, 1, 0), cell(0, 0, 1, 1)], as: .crossOut)
        work.undo()
        work.setMarks(.blank, at: [cell(0, 0, 1, 0)], as: .mark)
        #expect(work.canRedo && !work.canUndo)
    }
}
