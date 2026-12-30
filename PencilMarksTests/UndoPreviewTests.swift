// Tests for Undo in two taps: showing the next step, and taking it back.

import SwiftUI
@testable import PencilMarks
import Testing

@MainActor
struct UndoPreviewTests {
    private let session: GridPuzzleSession
    private let nextUndo = UndoPreview()
    private let benHall = TestGrid.cell(0, 1, 1, 4), cyLantern = TestGrid.cell(0, 2, 2, 2)

    init() throws { session = try OpenPuzzle().open() }

    private var words: String? { nextUndo.change.map(PuzzleWording(definition: session.definition).willUndo) }

    @Test func theFirstTapShowsAndTheSecondUndoes() {
        session.tap(benHall)
        session.tap(benHall)
        let work = session.work
        nextUndo.tap(in: session)
        #expect(session.work == work, "nothing changed yet")
        #expect(nextUndo.isReady && nextUndo.squares == [benHall])
        #expect(words == "Undo will change Ben and Hall from match to cross. Tap Undo again to do it.")
        nextUndo.tap(in: session)
        #expect(session.work.mark(at: benHall) == .no && !nextUndo.isReady && nextUndo.squares.isEmpty)
        #expect(session.status?.text == "Undone. Ben and Hall is a cross again.")
        #expect(session.place.square == nil, "no outline stays")
        // The next step has two taps of its own.
        nextUndo.tap(in: session)
        #expect(session.work.mark(at: benHall) == .no && nextUndo.squares == [benHall])
        nextUndo.tap(in: session)
        #expect(session.work.marks.isEmpty && nextUndo.taken == 2 && nextUndo.shown == 2)
        nextUndo.tap(in: session)
        #expect(!nextUndo.isReady && nextUndo.shown == 2, "nothing is left")
    }

    /// After anything else, the next tap shows the latest step and undoes nothing.
    @Test func aStepThatIsNotTheOneShownIsShownFirst() {
        session.tap(benHall)
        nextUndo.tap(in: session)
        nextUndo.cancel()
        #expect(!nextUndo.isReady && nextUndo.squares.isEmpty)
        nextUndo.tap(in: session)
        #expect(session.work.undoStack.count == 1 && nextUndo.isReady)
        // Even when nobody hid it, as when another device made the mark.
        session.tap(cyLantern)
        nextUndo.tap(in: session)
        #expect(session.work.undoStack.count == 2 && nextUndo.squares == [cyLantern])
        nextUndo.tap(in: session)
        #expect(session.work.marks == [benHall: .no])
    }

    @Test func theFirstTapGoesToTheSectionAndTheSecondStaysThere() throws {
        session.tap(cyLantern)
        session.open(try #require(session.definition.section(of: benHall)))
        nextUndo.tap(in: session)
        let section = session.place.section
        #expect(section.contains(cyLantern) && !session.work.marks.isEmpty)
        nextUndo.tap(in: session)
        #expect(session.place.section == section && session.work.marks.isEmpty)
    }

    /// Several squares of one step are shown together, and marks that help adds aren't.
    @Test func allSquaresOfAStepAreShown() {
        session.setHelp(HelpSettings(fillCrosses: true))
        session.tap(benHall, with: .match)
        nextUndo.tap(in: session)
        #expect(nextUndo.squares == [benHall])
        session.undo()
        let squares = (0..<3).map { TestGrid.cell(0, 1, 1, $0) }
        session.slide(over: squares)
        nextUndo.tap(in: session)
        #expect(Set(nextUndo.squares) == Set(squares) && words == "Undo will take away 3 crosses. Tap Undo again to do it.")
        nextUndo.tap(in: session)
        #expect(session.work.marks.isEmpty)
    }

    @Test func aRestartShowsEveryMarkThatWouldComeBack() {
        for square in [benHall, cyLantern] { session.tap(square) }
        session.restart()
        let section = session.place.section
        nextUndo.tap(in: session)
        #expect(Set(nextUndo.squares) == [benHall, cyLantern] && session.place.section == section)
        #expect(words == "Undo will bring back your marks and clues. Tap Undo again to do it.")
        nextUndo.tap(in: session)
        #expect(session.work.marks.count == 2)
    }

    /// Three quick taps show, undo and show the next step.
    @Test func quickTapsUndoNoMoreThanTheyShowed() {
        for square in [benHall, cyLantern] { session.tap(square) }
        for _ in 0..<3 { nextUndo.tap(in: session) }
        #expect(session.work.marks == [benHall: .no] && nextUndo.squares == [benHall])
    }

    /// The second tap of a double tap is known by its time and place, before the screen shows that the first one canceled.
    @Test func aSecondTapIsKnownByItsTimeAndPlace() {
        let tap = ScreenTap(time: 10, point: CGPoint(x: 100, y: 100)), window = Timing.Undo.doubleTap
        #expect(tap.isFollowed(at: 10, tap.point) && tap.isFollowed(at: 10 + window * 0.9, CGPoint(x: 115, y: 90)))
        #expect(!tap.isFollowed(at: 10 + window * 1.1, tap.point) && !tap.isFollowed(at: 10, CGPoint(x: 140, y: 100)))
    }

    /// Red, but clear on every square it can be around, also on the pink of a mistake, and under the words of the button.
    @Test(arguments: [UIUserInterfaceStyle.light, .dark])
    func theRedIsClearOnEverySquare(style: UIUserInterfaceStyle) {
        let traits = UITraitCollection(userInterfaceStyle: style)
        func parts(_ color: Color) -> [CGFloat] {
            var (red, green, blue, alpha): (CGFloat, CGFloat, CGFloat, CGFloat) = (0, 0, 0, 0)
            UIColor(color).resolvedColor(with: traits).getRed(&red, green: &green, blue: &blue, alpha: &alpha)
            return [red, green, blue]
        }
        func light(_ parts: [CGFloat]) -> CGFloat {
            let linear = parts.map { $0 <= 0.04045 ? $0 / 12.92 : pow(($0 + 0.055) / 1.055, 2.4) }
            return 0.2126 * linear[0] + 0.7152 * linear[1] + 0.0722 * linear[2]
        }
        func contrast(_ one: [CGFloat], _ other: [CGFloat]) -> CGFloat {
            (max(light(one), light(other)) + 0.05) / (min(light(one), light(other)) + 0.05)
        }
        let undo = parts(PageColor.undo), paper = parts(BoardColor.paper), wash = CGFloat(BoardColor.wrongShare)
        let wrong: [CGFloat] = zip(parts(BoardColor.wrong), paper).map { $0 * wash + $1 * (1 - wash) }
        #expect(contrast(undo, paper) >= 3 && contrast(undo, wrong) >= 3)
        #expect(contrast(undo, parts(PageColor.undoText)) >= 4.5)
    }

    /// The other squares that came along are counted.
    @Test func theWordsCountTheOtherSquares() {
        var change = GridChange(action: .mark, squares: [MarkChange(address: benHall, from: .blank, to: .yes),
                                                         MarkChange(address: cyLantern, from: .no, to: .blank)])
        let wording = PuzzleWording(definition: session.definition)
        #expect(wording.willUndo(change) == "Undo will change Ben and Hall from match to blank, and 1 other square. Tap Undo again to do it.")
        change.action = .clearWrongMatches
        #expect(wording.willUndo(change) == "Undo will bring back 1 cross. Tap Undo again to do it.")
    }
}
