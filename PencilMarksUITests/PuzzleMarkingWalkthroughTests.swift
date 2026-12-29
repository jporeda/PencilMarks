// Walks through marking a puzzle in the running app: taps, the menu of what
// they do, sliding, and checking a full grid.

import XCTest

@MainActor
final class PuzzleMarkingWalkthroughTests: XCTestCase {
    override func setUp() async throws { continueAfterFailure = false }

    func testATapGoesRoundAndUndoGoesBack() throws {
        let driver = try AppDriver.open(.garden())
        let undo = driver.app.buttons["Undo"]
        XCTAssertFalse(undo.isEnabled, "there is nothing to undo yet")
        let place = undo.frame, square = driver.square("Ada, Library").frame
        for mark in ["cross", "match", "blank"] {
            driver.tap("Ada, Library")
            driver.check("Ada, Library", is: mark)
        }
        // Three steps, of two taps each.
        for (before, after) in [("blank", "match"), ("match", "cross"), ("cross", "blank")] {
            driver.tap("Undo")
            driver.checkUndo(isReady: true)
            driver.check("Ada, Library", is: before)
            XCTAssertEqual(undo.frame, place)
            driver.tap("Undo")
            driver.checkUndo(isReady: false)
            driver.check("Ada, Library", is: after)
        }
        XCTAssertFalse(undo.isEnabled)
        XCTAssertEqual(undo.frame, place)
        XCTAssertEqual(driver.square("Ada, Library").frame, square, "Undo moves nothing")
    }

    /// While Undo waits for its second tap every other control is off, and a tap anywhere only cancels.
    func testAnyTapOnlyCancelsUndoInASection() throws {
        let driver = try AppDriver.open(.garden())
        driver.tap("Ada, Library")
        driver.checkEveryTapCancelsUndo(controls: ["Clues", "Matches", "Notes", "Highlight", "Category Titles", "Section to the Right", "Section Below",
                                                   "Whole Grid", "Names", "All Clues", "Next Clue", "Clue 1 done", "Help", "More", "Kitchen"],
                                        squares: ["Ada, Library", "Ben, Attic"]) {
            XCTAssertTrue(driver.app.buttons["Whole Grid"].exists)
            XCTAssertTrue(driver.app.buttons["Clues"].isSelected)
            XCTAssertEqual(driver.labelSwitch("Names").value as? String, "On")
            driver.check("Ada, Library", is: "cross")
            driver.check("Ben, Attic", is: "blank")
        }
        // A slide over squares crosses none out.
        driver.tap("Undo")
        driver.square("Ben, Library").press(forDuration: 0.05, thenDragTo: driver.square("Ben, Cellar"))
        driver.checkUndo(isReady: false, after: "a slide")
        driver.check("Ben, Library", is: "blank")
        // Then Undo starts anew, and the squares take taps.
        driver.tap("Ben, Library")
        driver.check("Ben, Library", is: "cross")
        driver.tap("Undo")
        driver.check("Ben, Library", is: "cross")
        driver.tap("Undo")
        driver.check("Ben, Library", is: "blank")
        driver.check("Ada, Library", is: "cross")
    }

    /// The second tap of a double tap doesn't do what the first one was kept from, and Undo takes both.
    func testDoubleTapsWhileUndoWaits() throws {
        let driver = try AppDriver.open(.garden())
        driver.tap("Ada, Library")
        driver.tap("Undo")
        driver.square("Ben, Attic").doubleTap()
        driver.checkUndo(isReady: false, after: "a double tap")
        driver.check("Ben, Attic", is: "blank")
        // On buttons too.
        driver.tap("Undo")
        driver.app.buttons["Highlight"].doubleTap()
        driver.checkUndo(isReady: false, after: "a double tap")
        XCTAssertTrue(driver.app.buttons["Highlight"].isSelected)
        driver.tap("Undo")
        driver.app.buttons["Help"].doubleTap()
        driver.checkUndo(isReady: false, after: "a double tap")
        XCTAssertTrue(driver.app.buttons["Highlight"].isHittable, "Help didn't open")
        driver.app.buttons["Undo"].doubleTap()
        driver.check("Ada, Library", is: "blank")
        XCTAssertFalse(driver.app.buttons["Undo"].isEnabled)
        // Nothing is left to undo, so everything is on again.
        XCTAssertTrue(driver.app.buttons["Highlight"].isEnabled)
    }

    /// Back leaves the puzzle, and nothing waits when it is opened again.
    func testBackLeavesWhileUndoWaits() throws {
        let driver = try AppDriver.open(.garden())
        driver.tap("Ada, Library")
        driver.tap("Undo")
        driver.goBack()
        driver.openPuzzle("Garden Party")
        driver.checkUndo(isReady: false, after: "Back")
        XCTAssertTrue(driver.app.buttons["Highlight"].isEnabled)
        driver.check("Ada, Library", is: "cross")
    }

    /// The first tap opens the section of what would change, and the second changes it there.
    func testUndoGoesToAnotherSection() throws {
        let driver = try AppDriver.open(.garden())
        driver.tap("Ada, Library")
        driver.tap("Section to the Right")
        XCTAssertTrue(driver.square("Ada, Lemon").waitForExistence(timeout: 10))
        driver.tap("Undo")
        driver.check("Ada, Library", is: "cross")
        driver.checkUndo(isReady: true)
        let place = driver.square("Ada, Library").frame
        driver.tap("Undo")
        driver.check("Ada, Library", is: "blank")
        XCTAssertEqual(driver.square("Ada, Library").frame, place)
    }

    /// On the whole grid, and in a section at the largest text size.
    func testTheMenuChoosesOneThingOrEverything() throws {
        for isLargest in AppDriver.textSizes {
            let driver = try AppDriver.open(.garden(), largestText: isLargest)
            if !isLargest { driver.tap("Whole Grid") }
            let menu = driver.app.buttons["What Taps Do"]
            XCTAssertEqual(menu.value as? String, "Everything")
            XCTAssertLessThanOrEqual(menu.frame.maxX, driver.app.frame.maxX)
            let place = menu.frame
            for (tool, mark) in [("Match", "match"), ("Clear", "blank"), ("Cross", "cross")] {
                driver.choose(tool, from: "What Taps Do")
                XCTAssertTrue(driver.app.buttons[tool].waitForNonExistence(timeout: 10), "choosing closes the menu")
                XCTAssertEqual(menu.value as? String, tool)
                XCTAssertEqual(menu.frame, place, "the button stays where it was")
                for _ in 0..<2 {
                    driver.tap("Ada, Library")
                    driver.check("Ada, Library", is: mark)
                }
            }
            driver.choose("Everything", from: "What Taps Do")
            XCTAssertEqual(menu.value as? String, "Everything")
            driver.tap("Ada, Library")
            driver.check("Ada, Library", is: "match")
        }
    }

    /// What the whole grid's menu says doesn't count in one section, and is still there afterwards.
    func testOneSectionAlwaysDoesEverythingInTurn() throws {
        let driver = try AppDriver.open(.garden()), menu = driver.app.buttons["What Taps Do"]
        driver.tap("Whole Grid")
        driver.choose("Match", from: "What Taps Do")
        driver.zoom(to: "People and Rooms")
        XCTAssertTrue(menu.waitForNonExistence(timeout: 10))
        for mark in ["cross", "match", "blank"] {
            driver.tap("Ada, Library")
            driver.check("Ada, Library", is: mark)
        }
        driver.square("Ada, Library").press(forDuration: 0.05, thenDragTo: driver.square("Ada, Attic"))
        for room in ["Library", "Kitchen", "Attic"] { driver.check("Ada, \(room)", is: "cross") }
        driver.tap("Whole Grid")
        XCTAssertTrue(menu.waitForExistence(timeout: 10))
        XCTAssertEqual(menu.value as? String, "Match")
    }

    /// Slides to the right from the first column too, where a swipe goes back elsewhere.
    func testSlideCrossesOutARowAndStaysOnThePuzzle() throws {
        let driver = try AppDriver.open(.garden())
        driver.square("Ada, Library").press(forDuration: 0.05, thenDragTo: driver.square("Ben, Cellar"))
        for room in ["Library", "Kitchen", "Attic", "Cellar"] { driver.check("Ada, \(room)", is: "cross") }
        driver.check("Ben, Cellar", is: "blank")
    }

    /// Marks say nothing on screen. Only what ends the puzzle does, over the clue box.
    func testMarksShowNoMessages() throws {
        let driver = try AppDriver.open(.manor()), app = driver.app
        for isWhole in [false, true] {
            if isWhole { driver.tap("Whole Grid") }
            let square = driver.square("Ada, Library")
            XCTAssertTrue(square.waitForExistence(timeout: 10))
            let place = square.frame
            square.tap()
            driver.check("Ada, Library", is: "cross")
            square.tap()
            driver.check("Ada, Library", is: "match")
            XCTAssertFalse(app.buttons["Hide Message"].exists)
            XCTAssertFalse(driver.button(startingWith: "Do This").exists)
            XCTAssertTrue(app.buttons["Next Clue"].isHittable)
            XCTAssertEqual(square.frame, place, "a mark moves nothing")
            square.tap()
        }
    }

    func testAFullGridThatIsRightIsSolved() throws {
        let driver = try AppDriver.open(.almostFull(wrong: false))
        for _ in 0..<2 { driver.tap("Cherry, Attic") }
        driver.tap("Check My Marks")
        driver.checkSays("Solved!")
        driver.tap("Look at My Grid")
        driver.check("Cherry, Attic", is: "match")
    }

    func testSolvingFromTheHelpPageShowsTheAnswerToo() throws {
        let driver = try AppDriver.open(.almostFull(wrong: false))
        for _ in 0..<2 { driver.tap("Cherry, Attic") }
        driver.tap("Help")
        driver.tap("Check My Marks")
        driver.checkSays("Solved!")
        driver.tap("Look at My Grid")
        driver.check("Cherry, Attic", is: "match")
    }

    func testAFullGridThatIsWrongShowsAClueAndTheWrongMatches() throws {
        let driver = try AppDriver.open(.almostFull(wrong: true))
        for _ in 0..<2 { driver.tap("Cherry, Attic") }
        driver.tap("Check My Marks")
        driver.checkSays("Not quite yet")
        let show = driver.app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Show the '"))
        driver.tap(show, named: "Show the Wrong Matches")
        XCTAssertTrue(show.firstMatch.waitForNonExistence(timeout: 10))
        driver.check("Ada, Kitchen", is: "match, marked red")
        // Clearing takes away much at once, so it asks first.
        driver.tap("Clear Them")
        driver.checkSays("Undo brings them back.")
        driver.tap("Cancel")
        driver.check("Ada, Kitchen", is: "match, marked red")
        driver.tap("Clear Them")
        driver.tap(driver.app.alerts.buttons.matching(NSPredicate(format: "label == 'Clear Them'")), named: "Clear Them")
        driver.check("Ada, Kitchen", is: "blank")
    }
}
