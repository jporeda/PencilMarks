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
