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
        for mark in ["match", "cross", "blank"] {
            driver.tap("Undo")
            driver.check("Ada, Library", is: mark)
        }
        XCTAssertFalse(undo.isEnabled)
        XCTAssertEqual(undo.frame, place)
        XCTAssertEqual(driver.square("Ada, Library").frame, square, "what Undo says moves nothing")
    }

    /// Undo opens the section of what it takes back.
    func testUndoGoesToAnotherSection() throws {
        let driver = try AppDriver.open(.garden())
        driver.tap("Ada, Library")
        driver.tap("Section to the Right")
        XCTAssertTrue(driver.square("Ada, Lemon").waitForExistence(timeout: 10))
        driver.tap("Undo")
        driver.check("Ada, Library", is: "blank")
        driver.checkSays("Undone. Ada and Library is blank again.")
    }

    /// At the usual and the largest text size.
    func testTheMenuChoosesOneThingOrEverything() throws {
        for isLargest in AppDriver.textSizes {
            let driver = try AppDriver.open(.garden(), largestText: isLargest)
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
            driver.choose("Match", from: "What Taps Do")
            square.tap()
            driver.check("Ada, Library", is: "match")
            XCTAssertFalse(app.buttons["Hide Message"].exists)
            XCTAssertFalse(driver.button(startingWith: "Do This").exists)
            XCTAssertTrue(app.buttons["Next Clue"].isHittable)
            XCTAssertEqual(square.frame, place, "a mark moves nothing")
            driver.choose("Clear", from: "What Taps Do")
            square.tap()
        }
    }

    func testAFullGridThatIsRightIsSolved() throws {
        let driver = try AppDriver.open(.almostFull(wrong: false))
        driver.choose("Match", from: "What Taps Do")
        driver.tap("Cherry, Attic")
        driver.tap("Check My Marks")
        driver.checkSays("Solved!")
        driver.tap("Look at My Grid")
        driver.check("Cherry, Attic", is: "match")
    }

    func testSolvingFromTheHelpPageShowsTheAnswerToo() throws {
        let driver = try AppDriver.open(.almostFull(wrong: false))
        driver.choose("Match", from: "What Taps Do")
        driver.tap("Cherry, Attic")
        driver.tap("Help")
        driver.tap("Check My Marks")
        driver.checkSays("Solved!")
        driver.tap("Look at My Grid")
        driver.check("Cherry, Attic", is: "match")
    }

    func testAFullGridThatIsWrongShowsAClueAndTheWrongMatches() throws {
        let driver = try AppDriver.open(.almostFull(wrong: true))
        driver.choose("Match", from: "What Taps Do")
        driver.tap("Cherry, Attic")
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
