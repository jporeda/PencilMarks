// Walks through working on a puzzle in the running app: marking, sliding,
// clues, the whole grid, coming back, and checking a full grid.

import XCTest

@MainActor
final class PuzzleWalkthroughTests: XCTestCase {
    override func setUp() async throws { continueAfterFailure = false }

    func testMarkUndoRedoAndClear() throws {
        let driver = try AppDriver.open(.garden())
        XCTAssertFalse(driver.app.buttons["Undo"].exists, "there is nothing to undo yet")
        driver.tap("Ada, Library")
        driver.check("Ada, Library", is: "cross")
        driver.tap("Undo")
        driver.check("Ada, Library", is: "blank")
        driver.tap("Redo")
        driver.check("Ada, Library", is: "cross")
        driver.tap("Ada, Library")
        driver.check("Ada, Library", is: "match")
        driver.tap("Ada, Library")
        driver.check("Ada, Library", is: "blank")
    }

    /// At the usual and the largest text size.
    func testTheMenuChoosesOneThingUntilEverythingIsBack() throws {
        for isLargest in [false, true] {
            let driver = try AppDriver.open(.garden(), largestText: isLargest)
            let everything = driver.app.buttons["Everything"], menu = driver.app.buttons["Just One"]
            XCTAssertTrue(everything.isSelected)
            XCTAssertLessThanOrEqual(everything.frame.maxX, menu.frame.minX + 0.5, "the menu is next to Everything")
            XCTAssertLessThanOrEqual(menu.frame.maxX, driver.app.frame.maxX)
            XCTAssertGreaterThan(everything.frame.minX, driver.app.frame.width * 0.2)
            let place = menu.frame
            for (tool, mark) in [("Match", "match"), ("Clear", "blank"), ("Cross", "cross")] {
                driver.choose(tool, from: "Just One")
                XCTAssertTrue(driver.app.buttons[tool].waitForNonExistence(timeout: 4), "choosing closes the menu")
                XCTAssertEqual(menu.value as? String, tool)
                XCTAssertEqual(menu.frame, place, "the button stays where it was")
                XCTAssertFalse(everything.isSelected)
                for _ in 0..<2 {
                    driver.tap("Ada, Library")
                    driver.check("Ada, Library", is: mark)
                }
            }
            driver.tap("Everything")
            XCTAssertTrue(everything.isSelected)
            driver.tap("Ada, Library")
            driver.check("Ada, Library", is: "match")
        }
    }

    func testMatchThenCrossOutTheOthers() throws {
        let driver = try AppDriver.open(.garden())
        driver.choose("Match", from: "Just One")
        driver.tap("Ben, Kitchen")
        driver.check("Ben, Kitchen", is: "match")
        driver.check("Ben, Library", is: "blank")
        driver.tap("Cross Out 6 Others")
        for names in ["Ben, Library", "Ben, Cellar", "Ada, Kitchen", "Alexandra Montgomery, Kitchen"] {
            driver.check(names, is: "cross")
        }
        driver.check("Ada, Library", is: "blank")
    }

    /// Slides to the right from the first column too, where a swipe goes back elsewhere.
    func testSlideCrossesOutARowAndStaysOnThePuzzle() throws {
        let driver = try AppDriver.open(.garden())
        driver.square("Ada, Library").press(forDuration: 0.05, thenDragTo: driver.square("Ben, Cellar"))
        for room in ["Library", "Kitchen", "Attic", "Cellar"] { driver.check("Ada, \(room)", is: "cross") }
        driver.check("Ben, Cellar", is: "blank")
        driver.tap("Undo")
        driver.check("Ada, Cellar", is: "blank")
        driver.check("Ada, Library", is: "blank")
    }

    func testGoToAClueLeftBehindAndOpenItsSections() throws {
        var seed = PuzzleSeed.garden()
        seed.done = [1, 2]
        seed.reading = 4
        let driver = try AppDriver.open(seed)
        driver.tap("Go to Clue 3")
        driver.tap("Cy and Lemon")
        XCTAssertTrue(driver.app.buttons["People and Cakes, Whole Grid"].waitForExistence(timeout: 4))
        // The squares are the new section's, not only the name above them.
        driver.tap("Cy, Lemon")
        driver.check("Cy, Lemon", is: "cross")
        driver.tap("Hide Done Clues (2)")
        XCTAssertFalse(driver.app.buttons["Clue 1: Ada does not go with Attic."].exists)
        XCTAssertTrue(driver.app.buttons["Show Done Clues (2)"].exists)
    }

    func testTheWholeGridAndTheArrowsOpenOtherSections() throws {
        let driver = try AppDriver.open(.garden())
        driver.tap("People and Rooms, Whole Grid")
        driver.tap("Cakes and Rooms")
        XCTAssertTrue(driver.square("Lemon, Library").waitForExistence(timeout: 4))
        XCTAssertFalse(driver.app.buttons["Section to the Right"].isEnabled, "the staircase ends here")
        XCTAssertFalse(driver.app.buttons["Section Below"].isEnabled)
        for (arrow, square) in [("Section Above", "Ada, Library"), ("Section to the Right", "Ada, Lemon"),
                                ("Section to the Left", "Ada, Library"), ("Section Below", "Lemon, Library")] {
            driver.tap(arrow)
            XCTAssertTrue(driver.square(square).waitForExistence(timeout: 4), arrow)
        }
    }

    func testTheArrowsAreInTheCornerAndTheTitleIsAtTheRight() throws {
        let driver = try AppDriver.open(.manor())
        let title = driver.button(startingWith: "People and"), first = driver.square("Ada, Library")
        let squares = first.exists ? first.frame : driver.app.buttons.matching(
            NSPredicate(format: "label BEGINSWITH 'Ada, '")).firstMatch.frame
        XCTAssertGreaterThan(title.frame.maxX, driver.app.frame.width - 12)
        for arrow in ["Section Above", "Section Below", "Section to the Left", "Section to the Right"] {
            let frame = driver.app.buttons[arrow].frame
            XCTAssertGreaterThanOrEqual(frame.minX, 0, arrow)
            XCTAssertLessThanOrEqual(frame.maxX, title.frame.minX + 0.5, arrow)
            XCTAssertLessThanOrEqual(frame.maxY, squares.minY + 0.5, arrow)
            XCTAssertGreaterThanOrEqual(min(frame.width, frame.height), 40, arrow)
        }
    }

    func testAPuzzleOpensWhereItWasLeft() throws {
        let driver = try AppDriver.open(.garden())
        driver.tap("Clue 4: Plum goes with Kitchen.")
        XCTAssertTrue(driver.square("Plum, Kitchen").waitForExistence(timeout: 4))
        driver.tap("Plum, Kitchen")
        driver.goBack()
        driver.openPuzzle("Garden Party")
        driver.check("Plum, Kitchen", is: "cross")
        XCTAssertTrue(driver.app.buttons["Cakes and Rooms, Whole Grid"].exists)
        driver.checkSays("Last mark: ")
        let clue = driver.app.buttons["Clue 4: Plum goes with Kitchen."]
        XCTAssertTrue((clue.value as? String ?? "").contains("being read"))
    }

    func testAFullGridThatIsRightIsSolved() throws {
        let driver = try AppDriver.open(.almostFull(wrong: false))
        driver.choose("Match", from: "Just One")
        driver.tap("Cherry, Attic")
        driver.tap("Check My Marks")
        driver.checkSays("Solved!")
        driver.tap("Look at My Grid")
        driver.check("Cherry, Attic", is: "match")
    }

    func testSolvingFromTheHelpPageShowsTheAnswerToo() throws {
        let driver = try AppDriver.open(.almostFull(wrong: false))
        driver.choose("Match", from: "Just One")
        driver.tap("Cherry, Attic")
        driver.tap("Help")
        driver.tap("Check My Marks")
        driver.checkSays("Solved!")
        driver.tap("Look at My Grid")
        driver.check("Cherry, Attic", is: "match")
    }

    func testAFullGridThatIsWrongShowsAClueAndTheWrongMatches() throws {
        let driver = try AppDriver.open(.almostFull(wrong: true))
        driver.choose("Match", from: "Just One")
        driver.tap("Cherry, Attic")
        driver.tap("Check My Marks")
        driver.checkSays("Not quite yet")
        let show = driver.app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Show the '"))
        driver.tap(show, named: "Show the Wrong Matches")
        XCTAssertTrue(show.firstMatch.waitForNonExistence(timeout: 4))
        driver.check("Ada, Kitchen", is: "match, marked red")
    }

    func testAClueAboutSeveralSectionsIsWhollyInView() throws {
        let driver = try AppDriver.open(.manor())
        let list = driver.app.scrollViews.containing(.button, identifier: "Clue 3 done").firstMatch.frame
        for label in ["Clue 3 done", "Dot and Library", "Done", "Partly Done"] {
            let button = driver.app.buttons[label]
            XCTAssertTrue(button.waitForExistence(timeout: 4), label)
            XCTAssertGreaterThanOrEqual(button.frame.minY, list.minY - 0.5, label)
            XCTAssertLessThanOrEqual(button.frame.maxY, list.maxY + 0.5, label)
            XCTAssertGreaterThanOrEqual(button.frame.height, 43.9, label)
        }
    }

    /// A column narrower than its word breaks the word inside.
    func testNoWordInTheMatchesTableBreaks() throws {
        let driver = try AppDriver.open(.manor())
        driver.tap("Matches")
        let cell = driver.app.buttons["Cy, Things"]
        XCTAssertTrue(cell.waitForExistence(timeout: 4))
        // The size the app draws the word at.
        let word = ("Lantern" as NSString).size(withAttributes: [.font: UIFont.systemFont(ofSize: 15)])
        XCTAssertGreaterThanOrEqual(cell.frame.width, word.width)
    }

    func testEverySquareOfTheLargestGridIsInView() throws {
        var seed = PuzzleSeed.garden()
        seed.clues = []
        seed.categories = ["A", "B", "C", "D", "E", "F"].map { letter in
            PuzzleSeed.Category(name: "Group \(letter)", items: (1...7).map { "\(letter)\($0)" } + ["\(letter) Birdwatching"])
        }
        let driver = try AppDriver.open(seed)
        let last = driver.square("A Birdwatching, B Birdwatching").frame
        XCTAssertLessThanOrEqual(last.maxX, driver.app.frame.maxX)
        guard driver.app.frame.width >= 402 else { return }
        XCTAssertLessThanOrEqual(last.maxY, driver.app.buttons["Matches"].frame.minY)
    }

    /// At the largest text eight rows don't fit, so a drag up and down moves the squares.
    func testScrollingALargeGridMarksNothing() throws {
        var seed = PuzzleSeed.garden()
        seed.clues = []
        seed.categories = ["A", "B", "C"].map { letter in
            PuzzleSeed.Category(name: "Group \(letter)", items: (1...8).map { "\(letter)\($0)" })
        }
        let driver = try AppDriver.open(seed, largestText: true)
        let before = driver.square("A2, B2").frame.minY
        driver.square("A3, B2").press(forDuration: 0.05, thenDragTo: driver.square("A1, B2"))
        XCTAssertLessThan(driver.square("A2, B2").frame.minY, before - 20, "the squares moved")
        XCTAssertFalse(driver.app.buttons["Undo"].exists, "nothing was marked")
    }

    func testTheTitleBarHasEverything() throws {
        for isLargest in [false, true] {
            var seed = PuzzleSeed.garden()
            seed.title = "Alexandra Montgomery"
            let driver = try AppDriver.open(seed, largestText: isLargest)
            let title = driver.app.navigationBars.staticTexts[seed.title]
            XCTAssertTrue(title.exists)
            XCTAssertLessThan(title.frame.minX, driver.app.frame.midX / 2, "the name is beside Back, not centred")
            driver.tap("Help")
            driver.tap("Back to Grid")
            driver.choose(isLargest ? "Edit Names" : "Restart Puzzle", from: "More")
            if !isLargest { driver.checkSays("Undo brings it all back.") }
            driver.tap("Cancel")
        }
    }

    func testTheLargestTextShowsOneClueAtATime() throws {
        let driver = try AppDriver.open(.garden(), largestText: true)
        driver.checkSays("1 of 4")
        driver.tap("Next Clue")
        driver.checkSays("Clue 2: Ben goes with Kitchen.")
        driver.choose("Match", from: "Just One")
        driver.tap("Ben, Kitchen")
        driver.tap("Cross Out 6 Others")
        driver.check("Ben, Library", is: "cross")
        // A message takes the clue's place until it is tapped.
        driver.tap("Crossed out 6 squares.")
        driver.tap("More for Clue 2")
        driver.tap("Back to Grid")
        driver.checkRunning("coming back from the clue's page")
    }
}
