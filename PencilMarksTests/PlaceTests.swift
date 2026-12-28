// Where the person was: saved, reopened, and never counted as work.

import Foundation
import Testing
@testable import PencilMarks

private func cell(_ ca: Int, _ ia: Int, _ cb: Int, _ ib: Int) -> CellAddress { TestGrid.cell(ca, ia, cb, ib) }

@MainActor
struct PlaceTests {
    @Test func aNewPuzzleOpensAtTheFirstClueWithHowToStart() throws {
        let session = try OpenPuzzle().open()
        #expect(session.place.clueID == session.clues[0].id)
        #expect(session.place.section == Manor.section(0, 2))
        #expect(session.status == PuzzleStatus("Tap a square for a cross, again for a match, and again to clear it."))
    }

    @Test func itOpensWhereItWasLeftWithTheDay() throws {
        let puzzle = try OpenPuzzle()
        let thursday = try #require(Calendar.current.date(from: DateComponents(year: 2026, month: 12, day: 24, hour: 21)))
        let session = try puzzle.open(now: thursday)
        session.read(session.clues[9].id)
        session.tap(cell(1, 4, 3, 1))
        let saturday = try puzzle.open(now: thursday.addingTimeInterval(2 * 86_400))
        #expect(saturday.place == session.place)
        #expect(saturday.place.section == Manor.section(3, 1))
        #expect(saturday.status == PuzzleStatus(title: "You stopped here on Thursday.", "Last mark: Hall and Plum, cross."))
        #expect(try puzzle.open(now: thursday).status == PuzzleStatus("Last mark: Hall and Plum, cross."))
    }

    @Test func oneTapCrossesOutWhatEveryMatchRulesOut() throws {
        let session = try OpenPuzzle().open()
        session.setHelp(HelpSettings(fillCrosses: false))
        #expect(session.squaresRuledOut.isEmpty)
        session.choose(.match)
        session.tap(cell(0, 0, 1, 0))
        session.tap(cell(0, 1, 2, 1))
        let squares = session.squaresRuledOut
        #expect(!squares.isEmpty && Set(squares).count == squares.count)
        session.crossOutRuledOut()
        #expect(session.squaresRuledOut.isEmpty && squares.allSatisfy { session.mark(at: $0).mark == .no })
        #expect(session.mark(at: cell(0, 0, 1, 0)).mark == .yes)
        session.undo()
        #expect(Set(session.squaresRuledOut) == Set(squares), "one change")
    }

    @Test func sectionsWhereAHighlightCrossesAreAmongTheHighlighted() throws {
        let session = try OpenPuzzle().open()
        for clue in session.clues {
            session.read(clue.id)
            let categories = Set(session.items(in: clue).map(\.category))
            #expect(session.crossingSections.isSubset(of: session.highlightedSections))
            #expect(session.crossingSections.isEmpty == (categories.count < 2), "\(clue.text)")
        }
        session.isHighlighting = false
        #expect(session.crossingSections.isEmpty)
    }

    @Test func movingAroundIsNotWorkOnThePuzzle() throws {
        let puzzle = try OpenPuzzle()
        puzzle.record.updatedAt = .distantPast
        let session = try puzzle.open()
        session.stepSection(by: 1)
        session.stepClue(by: 1)
        session.open(cell(0, 1, 1, 1))
        #expect(puzzle.record.updatedAt == .distantPast)
        #expect(try puzzle.open().place.square == cell(0, 1, 1, 1))
        session.choose(.match)
        session.tap(cell(0, 1, 1, 1))
        #expect(puzzle.record.updatedAt > .distantPast)
    }

    @Test func aPuzzleFromBeforePlacesOpensAtItsLastMark() throws {
        let puzzle = try OpenPuzzle(drawing: Manor.stuck)
        puzzle.record.madeCluesData = nil
        puzzle.record.placeData = nil
        let session = try puzzle.open()
        #expect(session.place.square == cell(2, 2, 3, 3))
        #expect(session.place.section == Manor.section(3, 2))
    }

    @Test(arguments: ["{}", "nonsense",
                      #"{"section":{"rowCategory":9,"columnCategory":9},"day":0,"square":{"a":{"category":0,"item":99},"b":{"category":1,"item":0}}}"#])
    func aDamagedPlaceNeverStopsAPuzzleOpening(saved: String) throws {
        let puzzle = try OpenPuzzle()
        puzzle.record.placeData = Data(saved.utf8)
        let session = try puzzle.open()
        #expect(session.definition.blocks.contains(session.place.section))
        #expect(session.place.square == nil)
        #expect(session.place.clueID == session.clues[0].id)
    }

    @Test func sectionsGoRoundAndCluesStopAtTheEnds() throws {
        let session = try OpenPuzzle().open()
        let start = session.place.section
        for _ in 0..<6 { session.stepSection(by: -1) }
        #expect(session.place.section == start)
        session.stepClue(by: -1)
        #expect(session.place.clueID == session.clues[0].id)
    }

    @Test func aClueKeepsTheOpenSectionWhenItIsAboutThatOne() throws {
        let session = try OpenPuzzle().open()
        session.open(Manor.section(3, 1))
        session.read(session.clues[2].id)
        #expect(session.place.section == Manor.section(3, 1))
        session.read(session.clues[6].id)
        #expect(session.place.section == Manor.section(0, 1))
    }

    @Test(arguments: [(0, nil), (1, "You stopped here yesterday."), (6, "You stopped here on Friday."),
                      (7, "You stopped here on December 17."), (400, "You stopped here on November 19, 2025.")])
    func theDayIsSaidTheWayPeopleDo(daysAgo: Int, expected: String?) throws {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .gmt
        let now = try #require(calendar.date(from: DateComponents(year: 2026, month: 12, day: 24, hour: 1)))
        let day = try #require(calendar.date(byAdding: .day, value: -daysAgo, to: now))
        for locale in ["en_US", "nl_NL"] {
            #expect(ReturnWording.stopped(day, now: now, calendar: calendar, locale: Locale(identifier: locale)) == expected)
        }
    }

    /// The staircase of four: three sections, then two, then one.
    @Test func directionsFollowTheStaircaseAndStopAtItsEdges() {
        let grid = Manor.definition
        let rows = grid.rowCategories, columns = grid.columnCategories
        func at(_ row: Int, _ column: Int) -> GridBlock { GridBlock(rowCategory: rows[row], columnCategory: columns[column]) }
        #expect(grid.section(.right, of: at(0, 0)) == at(0, 1))
        #expect(grid.section(.down, of: at(0, 1)) == at(1, 1))
        #expect(grid.section(.left, of: at(1, 1)) == at(1, 0))
        #expect(grid.section(.up, of: at(1, 0)) == at(0, 0))
        #expect(grid.section(.up, of: at(0, 0)) == nil)
        #expect(grid.section(.left, of: at(0, 0)) == nil)
        #expect(grid.section(.right, of: at(1, 1)) == nil, "the staircase ends here")
        #expect(grid.section(.down, of: at(0, 2)) == nil)
        #expect(grid.section(.down, of: at(2, 0)) == nil)
    }

    @Test func sectionsCountTheirMatches() throws {
        let session = try OpenPuzzle(drawing: Manor.stuck).open()
        #expect(session.matchCount(in: Manor.section(0, 1)) == 1)
        #expect(session.matchCount(in: Manor.section(3, 1)) == 0)
        #expect(session.evaluation.matches.count == 3 && session.matchesNeeded == 30)
        let table = ResultsSummary(definition: session.definition, evaluation: session.evaluation)
        #expect(table.rows[3].cells.map(\.square) == [cell(0, 3, 1, 2), nil, nil])
    }
}
