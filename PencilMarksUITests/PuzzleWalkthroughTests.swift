// Walks through working on a puzzle in the running app: marking, sliding,
// clues, the whole grid, coming back, and checking a full grid.

import XCTest

@MainActor
final class PuzzleWalkthroughTests: XCTestCase {
    override func setUp() async throws { continueAfterFailure = false }

    func testATapGoesRoundAndThereIsNoUndo() throws {
        let driver = try AppDriver.open(.garden())
        driver.tap("Ada, Library")
        driver.check("Ada, Library", is: "cross")
        XCTAssertFalse(driver.app.buttons["Undo"].exists)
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
            XCTAssertLessThanOrEqual(menu.frame.maxX, everything.frame.minX + 0.5, "the menu is before Everything")
            XCTAssertLessThanOrEqual(everything.frame.maxX, driver.app.frame.maxX)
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
    }

    func testOneClueAtATimeOpensItsSections() throws {
        let driver = try AppDriver.open(.garden())
        driver.checkSays("Clue 1 of 4: Ada does not go with Attic.")
        XCTAssertFalse(driver.app.buttons["Previous Clue"].isEnabled)
        XCTAssertFalse(driver.app.buttons["Partly Done"].exists)
        driver.tap("Clue 1 done")
        XCTAssertEqual(driver.app.buttons["Clue 1 done"].value as? String, "Done")
        driver.tap("Next Clue")
        driver.tap("Next Clue")
        driver.checkSays("Clue 3 of 4")
        driver.tap("Cy and Lemon")
        // The squares are the new section's, not only the name above them.
        driver.tap("Cy, Lemon")
        driver.check("Cy, Lemon", is: "cross")
        driver.checkSays("People and Cakes")
        driver.tap("Previous Clue")
        driver.checkSays("Clue 2 of 4")
    }

    func testTheBoxShowsCluesMatchesOrNotesAndOpensAllClues() throws {
        let driver = try AppDriver.open(.garden())
        let notes = driver.app.textViews["Notes"]
        XCTAssertTrue(driver.app.buttons["Clues"].isSelected)
        driver.tap("Notes")
        XCTAssertTrue(notes.waitForExistence(timeout: 4))
        notes.tap()
        notes.typeText("Ask Ben")
        driver.tap("Done")
        driver.tap("Matches")
        XCTAssertTrue(driver.app.buttons["Cy, Rooms"].waitForExistence(timeout: 4))
        driver.tap("Notes")
        XCTAssertEqual(notes.value as? String, "Ask Ben")
        driver.tap("Clues")
        driver.tap("All Clues")
        driver.tap("Clue 4: Plum goes with Kitchen.")
        driver.checkSays("Clue 4 of 4")
        XCTAssertTrue(driver.square("Plum, Kitchen").waitForExistence(timeout: 4))
    }

    func testTheWholeGridAndTheArrowsOpenOtherSections() throws {
        let driver = try AppDriver.open(.garden())
        driver.tap("Whole Grid")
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

    /// From the top: clue, grid, controls. The arrows are at the right, beside two rows of three.
    func testTheControlsAreAtTheBottomInTheirOrder() throws {
        let driver = try AppDriver.open(.manor())
        func frame(_ label: String) -> CGRect { driver.app.buttons[label].firstMatch.frame }
        let squares = driver.app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Ada, '")).firstMatch.frame
        XCTAssertLessThan(frame("Next Clue").maxY, squares.minY)
        XCTAssertLessThan(frame("All Clues").maxY, squares.minY)
        let rows = [["Whole Grid", "Clues", "Matches"], ["Notes", "Just One", "Everything"]].map { $0.map(frame) }
        for row in rows {
            for (left, right) in zip(row, row.dropFirst()) {
                XCTAssertLessThanOrEqual(left.maxX, right.minX + 0.5)
                XCTAssertEqual(left.minY, right.minY, accuracy: 1)
            }
            for button in row { XCTAssertGreaterThanOrEqual(min(button.width, button.height), 43.9) }
        }
        XCTAssertGreaterThan(rows[0][0].minY, squares.maxY)
        XCTAssertLessThanOrEqual(rows[0][0].maxY, rows[1][0].minY + 0.5)
        for arrow in ["Section Above", "Section Below", "Section to the Left", "Section to the Right"] {
            XCTAssertGreaterThanOrEqual(frame(arrow).minX, rows[0][2].maxX, arrow)
            XCTAssertLessThanOrEqual(frame(arrow).maxX, driver.app.frame.maxX, arrow)
            XCTAssertGreaterThanOrEqual(frame(arrow).minY, rows[0][0].minY - 1, arrow)
            XCTAssertGreaterThanOrEqual(min(frame(arrow).width, frame(arrow).height), 40, arrow)
        }
    }

    func testAPuzzleOpensWhereItWasLeft() throws {
        let driver = try AppDriver.open(.garden())
        for _ in 1..<4 { driver.tap("Next Clue") }
        XCTAssertTrue(driver.square("Plum, Kitchen").waitForExistence(timeout: 4))
        driver.tap("Plum, Kitchen")
        driver.goBack()
        driver.openPuzzle("Garden Party")
        driver.check("Plum, Kitchen", is: "cross")
        driver.checkSays("Cakes and Rooms")
        driver.checkSays("Last mark: ")
        driver.checkSays("Clue 4 of 4: Plum goes with Kitchen.")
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
        // Clearing can't be taken back, so it asks first.
        driver.tap("Clear Them")
        driver.checkSays("You can't undo this.")
        driver.tap("Cancel")
        driver.check("Ada, Kitchen", is: "match, marked red")
        driver.tap("Clear Them")
        driver.tap(driver.app.alerts.buttons.matching(NSPredicate(format: "label == 'Clear Them'")), named: "Clear Them")
        driver.check("Ada, Kitchen", is: "blank")
    }

    func testAClueAboutSeveralSectionsIsWhollyInView() throws {
        let driver = try AppDriver.open(.manor())
        let bottom = driver.app.descendants(matching: .any).matching(NSPredicate(format: "label == 'People and Rooms'"))
            .firstMatch.frame.minY
        for label in ["Clue 3 done", "All Clues", "Dot and Library", "Dot and Cherry", "Library and Cherry"] {
            let button = driver.app.buttons[label]
            XCTAssertTrue(button.waitForExistence(timeout: 4), label)
            XCTAssertGreaterThanOrEqual(button.frame.minY, driver.app.navigationBars.firstMatch.frame.maxY - 0.5, label)
            XCTAssertLessThanOrEqual(button.frame.maxY, bottom + 0.5, label)
            XCTAssertGreaterThanOrEqual(button.frame.height, 43.9, label)
        }
    }

    /// The largest puzzles leave the clue little room; its buttons are then one tap away.
    func testTheRestOfAClueIsOneTapAwayInALargePuzzle() throws {
        var seed = PuzzleSeed.garden()
        let more = (1...4).map { ["\($0)E", "\($0)F", "\($0)G", "\($0)H"] }
        for index in seed.categories.indices { seed.categories[index].items += more[index] }
        for letter in ["K", "L", "M"] {
            seed.categories.append(PuzzleSeed.Category(name: "Group \(letter)", items: (1...8).map { "\(letter)\($0)" }))
        }
        seed.reading = 3
        let driver = try AppDriver.open(seed)
        driver.tap("Rest of the Clue")
        XCTAssertTrue(driver.app.buttons["Start of the Clue"].waitForExistence(timeout: 4))
        driver.tap("Library and Lemon")
        XCTAssertTrue(driver.square("Lemon, Library").waitForExistence(timeout: 4))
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
        XCTAssertGreaterThanOrEqual(driver.app.buttons["Everything"].frame.height, 43.9)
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
        XCTAssertFalse(driver.app.buttons.matching(NSPredicate(format: "value == 'cross' OR value == 'match'"))
            .firstMatch.exists, "nothing was marked")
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
            if !isLargest { driver.checkSays("You can't undo this.") }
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
