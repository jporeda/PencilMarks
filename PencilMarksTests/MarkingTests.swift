// Marking an open puzzle: what each tool does, what is offered after it,
// what one Undo takes back, and what the status row says.

import Foundation
import Testing
@testable import PencilMarks

private func cell(_ ca: Int, _ ia: Int, _ cb: Int, _ ib: Int) -> CellAddress { TestGrid.cell(ca, ia, cb, ib) }

@MainActor
struct MarkingTests {
    private let puzzle: OpenPuzzle
    private let session: GridPuzzleSession
    private let cyLantern = cell(0, 2, 2, 2)
    private let benHall = cell(0, 1, 1, 4)
    private let benCellar = cell(0, 1, 1, 3)

    init() throws {
        puzzle = try OpenPuzzle()
        session = try puzzle.open()
    }

    private func tap(_ tool: MarkTool, _ square: CellAddress) {
        session.choose(tool)
        session.tap(square)
    }

    private func takeOffer() throws { session.accept(try #require(session.status?.offer)) }

    @Test func tapsGoFromCrossToMatchToBlank() {
        #expect(session.tool == .everything)
        for mark in [CellMark.no, .yes, .blank, .no] {
            session.tap(benHall)
            #expect(session.work.mark(at: benHall) == mark)
        }
        #expect(session.work.undoStack.count == 4)
        session.undo()
        session.undo()
        #expect(session.work.mark(at: benHall) == .yes)
    }

    @Test func eachSquareGoesRoundByItself() {
        session.tap(benHall)
        session.tap(cyLantern)
        session.tap(benHall)
        #expect(session.work.marks == [benHall: .yes, cyLantern: .no])
    }

    @Test func aCrossMadeByHelpTurnsIntoAMatch() {
        session.setHelp(HelpSettings(fillCrosses: true))
        session.tap(benHall, with: .match)
        session.tap(benCellar)
        #expect(session.work.mark(at: benCellar) == .yes)
    }

    @Test func crossFillsOnlyBlankSquares() {
        tap(.cross, benHall)
        #expect(session.work.mark(at: benHall) == .no)
        #expect(session.status?.text == "Ben and Hall: cross")
        session.tap(benHall)
        #expect(session.work.mark(at: benHall) == .no)
        #expect(session.status?.text == "Ben and Hall is already a cross.")
        tap(.match, benHall)
        session.tap(benHall)
        #expect(session.work.mark(at: benHall) == .yes)
        #expect(session.work.undoStack.count == 2, "taps that change nothing are no steps")
    }

    @Test func aChosenToolStaysAndDoesOneThing() {
        session.choose(.match)
        #expect(session.status?.text == "Taps only make matches.")
        session.tap(cyLantern)
        session.tap(cyLantern)
        session.tap(benHall)
        #expect(session.tool == .match)
        #expect(session.work.marks == [cyLantern: .yes, benHall: .yes])
        session.choose(.clear)
        for square in [cyLantern, benHall, benCellar] { session.tap(square) }
        #expect(session.tool == .clear)
        #expect(session.work.marks.isEmpty)
    }

    /// VoiceOver's own actions on a square use this.
    @Test func aToolForOneTapLeavesTheChosenOne() {
        session.tap(benHall, with: .match)
        #expect(session.work.mark(at: benHall) == .yes)
        #expect(session.tool == .everything)
    }

    /// One section always goes from blank to cross to match, and slides cross out, whatever the whole grid's taps do.
    @Test func oneSectionTakesTapsAndSlidesItsOwnWay() {
        session.choose(.match)
        for mark in [CellMark.no, .yes, .blank] {
            session.tap(benHall, with: .everything)
            #expect(session.work.mark(at: benHall) == mark)
        }
        session.slide(over: [benCellar, benHall], with: .everything)
        #expect(session.work.marks == [benCellar: .no, benHall: .no])
        #expect(session.tool == .match, "the whole grid keeps its own")
    }

    @Test func aMatchAndItsCrossesAreOneUndo() throws {
        tap(.match, cyLantern)
        #expect(session.status?.text == "Cy and Lantern: match")
        #expect(session.status?.offer?.title == "Cross Out 8 Others")
        try takeOffer()
        #expect(session.work.marks.count == 9)
        #expect(session.status?.text == "Crossed out 8 squares.")
        #expect(session.status?.offer == .doThisEveryTime)
        session.undo()
        #expect(session.work.marks.isEmpty)
        #expect(session.status?.text == "Undone. Cy and Lantern is blank again. 8 crosses are gone.")
        session.redo()
        #expect(session.work.marks.count == 9)
    }

    @Test func doThisEveryTimeIsForThisPuzzle() throws {
        tap(.match, cyLantern)
        try takeOffer()
        try takeOffer()
        #expect(session.help == HelpSettings(fillCrosses: true))
        #expect(session.status?.text == "Crosses now fill in by themselves in this puzzle.")
        tap(.match, benHall)
        #expect(session.mark(at: benCellar) == EffectiveMark(mark: .no, isFromHelp: true))
        #expect(session.status?.offer == nil, "nothing is left to cross out")
    }

    @Test func aSlideCrossesTheBlankSquaresAsOneChange() {
        session.tap(benHall, with: .match)
        session.slide(over: (0..<5).map { cell(0, 1, 1, $0) })
        #expect(session.work.marks.count == 5)
        #expect(session.work.mark(at: benHall) == .yes)
        #expect(session.status?.text == "Crossed out 4 squares.")
        session.undo()
        #expect(session.work.marks == [benHall: .yes])
        #expect(session.status?.text == "Undone. 4 crosses are gone.")
    }

    @Test func aSlideWithMatchChosenMarksOnlyWhereItEnds() {
        session.choose(.match)
        session.slide(over: [benHall, benCellar])
        #expect(session.work.marks == [benCellar: .yes])
    }

    @Test func aSlideOverNothingBlankIsNoStep() {
        session.slide(over: [benHall, benCellar])
        session.slide(over: [benHall, benCellar])
        #expect(session.work.undoStack.count == 1)
    }

    @Test func clearingAMatchOffersItsCrosses() throws {
        tap(.match, benHall)
        try takeOffer()
        // Another match explains the cross where its row meets Ben's match's column.
        tap(.match, cell(0, 0, 1, 0))
        let kept: Set = [cell(0, 0, 1, 4), cell(0, 1, 1, 0)]
        tap(.clear, benHall)
        #expect(session.status?.text == "Ben and Hall cleared.")
        #expect(session.status?.offer?.title == "Clear Its 6 Crosses")
        try takeOffer()
        #expect(Set(session.work.marks.filter { $0.value == .no }.keys) == kept)
        session.undo()
        #expect(session.work.marks.count == 10)
        #expect(session.status?.text == "Undone. Ben and Hall is a match again. 6 crosses are back.")
    }

    @Test func aSecondMatchInALineOffersToKeepOnlyTheNewOne() throws {
        tap(.match, benHall)
        try takeOffer()
        tap(.match, benCellar)
        #expect(session.status?.text == "Ben now has two matches in Rooms.")
        #expect(session.status?.offer?.title == "Keep Only Cellar")
        let before = session.work.marks
        try takeOffer()
        #expect(session.work.mark(at: benHall) == .blank)
        // Ben's own row stays crossed, as Cellar explains it; Hall's column goes.
        #expect(session.work.marks.count == 4)
        #expect(session.status?.offer?.title == "Cross Out 5 Others")
        try takeOffer()
        session.undo()
        #expect(session.work.mark(at: benHall) == .yes)
        #expect(session.work.mark(at: benCellar) == .no)
        #expect(session.work.marks.count == before.count)
    }

    @Test func aColumnWithTwoMatchesIsToldFromTheColumnsSide() {
        tap(.match, benHall)
        tap(.match, cell(0, 2, 1, 4))
        #expect(session.status?.text == "Hall now has two matches in People.")
        #expect(session.status?.offer?.title == "Keep Only Cy")
    }

    @Test func clearLeavesMarksMadeByHelp() {
        session.setHelp(HelpSettings(fillCrosses: true))
        tap(.match, benHall)
        tap(.clear, benCellar)
        #expect(session.mark(at: benCellar).mark == .no)
        #expect(session.status?.text.contains("switch that off in Help") == true)
    }

    @Test func theSlideTipIsSaidOnceEver() throws {
        for item in 0..<2 { session.tap(cell(0, 0, 1, item)) }
        session.tap(cell(0, 3, 2, 2))
        #expect(session.status?.text == "Dot and Lantern: cross", "not one row or column")
        for item in 1..<4 { session.tap(cell(0, item, 1, 4)) }
        #expect(session.status?.text == PuzzleWording.slideTip)
        for item in 0..<3 { session.tap(cell(0, 4, 3, item)) }
        #expect(session.status?.text != PuzzleWording.slideTip)
        let again = try OpenPuzzle().record
        let other = try GridPuzzleSession(record: again, context: puzzle.container.mainContext,
                                          slideTip: SlideTip(defaults: puzzle.defaults))
        #expect(other.slideTip.wasShown)
    }

    @Test func undoOpensTheSectionOfTheChange() {
        session.tap(cell(2, 1, 1, 1))
        session.open(Manor.section(0, 3))
        session.undo()
        #expect(session.place.section == Manor.section(2, 1))
        #expect(session.status?.text == "Undone. Kitchen and Key is blank again.")
    }

    @Test func restartIsOneUndoWithCluesAndFinished() throws {
        session.tap(benHall)
        let ids = session.clues.map(\.id)
        session.setClueState(.done, id: ids[0])
        session.setClueState(.partlyDone, id: ids[1])
        session.setClueNote("my note", id: ids[2])
        session.setFinished(true)
        let clues = session.clues
        session.restart()
        #expect(session.work.marks.isEmpty && !session.isFinished)
        #expect(session.clues.allSatisfy { $0.state == .notDone })
        #expect(session.clues[2].note == "my note")
        #expect(session.status?.text == "Puzzle restarted.")

        let reopened = try puzzle.open()
        reopened.undo()
        #expect(reopened.work.marks == [benHall: .no])
        #expect(reopened.clues == clues && reopened.isFinished)
        #expect(reopened.status?.text == "Undone. Your marks and clues are back.")
        reopened.setClueState(.done, id: ids[4])
        reopened.redo()
        #expect(reopened.clues.allSatisfy { $0.state == .notDone } && !reopened.isFinished)
        reopened.undo()
        #expect(reopened.clues[4].state == .done, "ticked between undo and redo")
        reopened.undo()
        #expect(reopened.work.marks.isEmpty, "the history from before the restart is still there")
        #expect(reopened.clues[0].state == .done, "other steps leave clues alone")
    }

    @Test func restartingAnUntouchedPuzzleIsNoStep() {
        session.restart()
        #expect(!session.canUndo)
    }

    @Test func aFullGridOffersACheckOrFinishing() throws {
        for isMade in [true, false] {
            let full = try OpenPuzzle(isMade: isMade, drawing: Manor.solved)
            let session = try full.open()
            session.choose(.clear)
            session.tap(benCellar)
            session.choose(.match)
            session.tap(benCellar)
            #expect(session.status?.text == "Every row has a match.")
            #expect(session.status?.offer?.title == (isMade ? "Check My Marks" : "Mark as Finished"))
            if !isMade {
                session.accept(.markAsFinished)
                #expect(session.isFinished)
            }
        }
    }

    @Test func aSlideStaysInOneRowOrColumn() {
        let cakesAndRooms = Manor.section(3, 1)
        #expect(cakesAndRooms.run(from: cell(3, 1, 1, 3), to: cell(3, 2, 1, 0))
            == [3, 2, 1, 0].map { cell(3, 1, 1, $0) })
        #expect(cakesAndRooms.run(from: cell(3, 1, 1, 3), to: cell(3, 4, 1, 2))
            == [1, 2, 3, 4].map { cell(3, $0, 1, 3) })
        #expect(cakesAndRooms.run(from: cell(3, 1, 1, 3), to: cell(0, 1, 1, 3)) == [cell(3, 1, 1, 3)])
    }
}
