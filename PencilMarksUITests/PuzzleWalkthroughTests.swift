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
    func testTheMenuChoosesOneThingOrEverything() throws {
        for isLargest in [false, true] {
            let driver = try AppDriver.open(.garden(), largestText: isLargest)
            let menu = driver.app.buttons["What Taps Do"]
            XCTAssertEqual(menu.value as? String, "Everything")
            XCTAssertLessThanOrEqual(menu.frame.maxX, driver.app.frame.maxX)
            let place = menu.frame
            for (tool, mark) in [("Match", "match"), ("Clear", "blank"), ("Cross", "cross")] {
                driver.choose(tool, from: "What Taps Do")
                XCTAssertTrue(driver.app.buttons[tool].waitForNonExistence(timeout: 4), "choosing closes the menu")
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

    /// Cleared for this clue only; the next one is highlighted again.
    func testHighlightIsClearedAndComesBack() throws {
        let driver = try AppDriver.open(.garden())
        let highlight = driver.app.buttons["Highlight"]
        func mentioned() -> Int {
            driver.app.buttons.matching(NSPredicate(format: "value == \"in the clue you're reading\"")).count
        }
        XCTAssertTrue(highlight.isSelected)
        XCTAssertEqual(mentioned(), 2)
        driver.tap("Highlight")
        XCTAssertFalse(highlight.isSelected)
        XCTAssertEqual(mentioned(), 0)
        driver.tap("Highlight")
        XCTAssertEqual(mentioned(), 2)
        driver.tap("Highlight")
        driver.tap("Next Clue")
        XCTAssertTrue(highlight.isSelected)
        XCTAssertGreaterThan(mentioned(), 0)
    }

    /// Squares are marked as in one section, the arrows and marks move the
    /// open section, and only Select leaves the whole grid.
    func testTheWholeGridIsPlayedAndSelectGoesToASection() throws {
        let driver = try AppDriver.open(.garden())
        driver.tap("Whole Grid")
        XCTAssertFalse(driver.app.buttons["Whole Grid"].exists, "Select is in its place")
        XCTAssertTrue(driver.app.buttons["Select People and Rooms"].waitForExistence(timeout: 4))
        for control in ["Clues", "Matches", "Notes", "Highlight", "What Taps Do", "All Clues", "Next Clue"] {
            XCTAssertTrue(driver.app.buttons[control].firstMatch.isHittable, control)
        }
        driver.tap("Ada, Library")
        driver.check("Ada, Library", is: "cross")
        driver.tap("Ada, Library")
        driver.check("Ada, Library", is: "match")
        driver.tap("Next Section")
        XCTAssertTrue(driver.app.buttons["Select People and Cakes"].waitForExistence(timeout: 4))
        driver.tap("Lemon, Library")
        XCTAssertTrue(driver.app.buttons["Select Cakes and Rooms"].waitForExistence(timeout: 4),
                      "the section of the last mark is the open one")
        XCTAssertTrue(driver.square("Ada, Library").exists, "marking doesn't leave the whole grid")
        driver.tap("Select Cakes and Rooms")
        XCTAssertTrue(driver.app.buttons["Whole Grid"].waitForExistence(timeout: 4))
        XCTAssertFalse(driver.square("Ada, Library").exists)
        XCTAssertTrue(driver.square("Lemon, Library").exists)
    }

    func testReturnIsAtTheBottomAndCluesAreAddedFromTheTop() throws {
        let driver = try AppDriver.open(.garden())
        driver.tap("Ada")
        let back = driver.app.buttons["Return"]
        XCTAssertTrue(back.waitForExistence(timeout: 4))
        XCTAssertGreaterThan(back.frame.minY, driver.app.frame.height * 0.8)
        XCTAssertGreaterThan(back.frame.width, driver.app.frame.width * 0.85)
        XCTAssertFalse(driver.app.buttons["Add Clues"].exists)
        driver.tap("Return")
        driver.tap("All Clues")
        XCTAssertLessThan(driver.app.buttons["Add Clues"].frame.maxY, driver.app.frame.height * 0.2)
        XCTAssertFalse(driver.app.buttons["Type Clues"].exists)
        driver.choose("Type Clues", from: "Add Clues")
        XCTAssertTrue(driver.app.keyboards.firstMatch.waitForExistence(timeout: 6), "ready to type at once")
        driver.app.typeText("Cy goes with Cellar.\n")
        driver.checkSays("Clue 5: Cy goes with Cellar.")
        driver.choose("Import or Take Photo", from: "Add Clues")
        XCTAssertTrue(driver.app.navigationBars["Import Clues"].waitForExistence(timeout: 6))
        XCTAssertTrue(driver.app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Choose a Photo'")).firstMatch.exists)
        driver.tap("Cancel")
        driver.tap("Back to Grid")
        driver.checkSays("Clue 1 of 5")
    }

    /// A name's page: its properties can be read and filled in, and only the clues that name it are listed.
    func testANamesPropertiesAndClues() throws {
        for isLargest in [false, true] {
            let driver = try AppDriver.open(.manorWithProperties(), largestText: isLargest)
            driver.tap("Dot")
            driver.checkSays("2 clues mention Dot")
            XCTAssertFalse(driver.button(startingWith: "Show All").exists)
            XCTAssertFalse(driver.app.buttons["Clue 1: Cy goes with Lantern."].exists)
            driver.value(of: "Age", is: "Not filled in")
            driver.tap("Eye color")
            driver.checkSays("Changes here apply to every puzzle in Manor.")
            driver.type("Violet", into: "Eye color for Dot")
            driver.closeKeyboardIfLarge(isLargest)
            driver.tap("Save")
            driver.value(of: "Eye color", is: "Violet")
            driver.tap("Age")
            driver.type("27", into: "Age for Dot")
            driver.closeKeyboardIfLarge(isLargest)
            driver.tap("Save")
            driver.value(of: "Age", is: "27")
            driver.tap("Return")
            driver.tap("Ada")
            driver.value(of: "Age", is: "34")
            driver.value(of: "Eye color", is: "Not filled in")
        }
    }

    func testANameWithoutPropertiesSaysWhyAndCanGetSome() throws {
        let loose = try AppDriver.open(.garden())
        loose.tap("Ada")
        loose.checkSays("This puzzle is not in a series")
        loose.checkSays("1 clue mentions Ada")

        let driver = try AppDriver.open(.manor())
        driver.tap("Ada")
        driver.checkSays("People has no properties yet.")
        driver.checkSays("No clues mention Ada")
        driver.tap("Add Properties")
        driver.tap("Add all 6 suggested properties")
        driver.checkSays("Added 6 properties")
        driver.tap("Save")
        driver.value(of: "Left- or right-handed", is: "Not filled in")
    }

    /// "Find a Name" opens the same page, and goes back to All Clues.
    func testFindANameOpensItsPageOverAllClues() throws {
        let driver = try AppDriver.open(.garden())
        driver.tap("All Clues")
        driver.tap("Find a Name")
        driver.tap("Kitchen")
        driver.checkSays("2 clues mention Kitchen")
        driver.tap("Return")
        XCTAssertTrue(driver.app.buttons["Find a Name"].waitForExistence(timeout: 4))
        XCTAssertTrue(driver.app.buttons["Return"].isHittable)
    }

    func testMatchThenCrossOutTheOthers() throws {
        let driver = try AppDriver.open(.garden())
        driver.choose("Match", from: "What Taps Do")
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

    /// Names and Icons are never both on, one can be switched off again, and the choice is remembered.
    func testTheWholeGridShowsNamesOrIcons() throws {
        let driver = try AppDriver.open(.garden())
        driver.tap("Whole Grid")
        let names = driver.app.buttons["Names"], icons = driver.app.buttons["Icons"]
        XCTAssertTrue(names.waitForExistence(timeout: 4))
        XCTAssertFalse(names.isSelected || icons.isSelected, "neither is on at first")
        names.tap()
        XCTAssertTrue(names.isSelected && !icons.isSelected)
        icons.tap()
        XCTAssertTrue(icons.isSelected && !names.isSelected)
        driver.tap("Next Section")
        driver.tap("Select People and Cakes")
        XCTAssertTrue(driver.square("Ada, Lemon").waitForExistence(timeout: 4))
        driver.tap("Whole Grid")
        XCTAssertTrue(icons.waitForExistence(timeout: 4))
        XCTAssertTrue(icons.isSelected, "the choice is remembered")
        icons.tap()
        XCTAssertFalse(names.isSelected || icons.isSelected)
        names.tap()
        driver.tap("Cellar")
        XCTAssertTrue(driver.app.staticTexts["Cellar"].waitForExistence(timeout: 4), "a name opens its page")
    }

    func testTheWholeGridAndTheArrowsOpenOtherSections() throws {
        let driver = try AppDriver.open(.garden())
        driver.tap("Whole Grid")
        driver.tap("Next Section")
        driver.tap("Next Section")
        driver.tap("Select Cakes and Rooms")
        XCTAssertTrue(driver.square("Lemon, Library").waitForExistence(timeout: 4))
        XCTAssertFalse(driver.app.buttons["Section to the Right"].isEnabled, "the staircase ends here")
        XCTAssertFalse(driver.app.buttons["Section Below"].isEnabled)
        for (arrow, square) in [("Section Above", "Ada, Library"), ("Section to the Right", "Ada, Lemon"),
                                ("Section to the Left", "Ada, Library"), ("Section Below", "Lemon, Library")] {
            driver.tap(arrow)
            XCTAssertTrue(driver.square(square).waitForExistence(timeout: 4), arrow)
        }
    }

    /// Every button is in a corner the grid leaves empty, beside or above the
    /// squares and not under them, also with a 20-letter name beside the grid.
    func testTheWholeGridsButtonsAreInItsEmptyCorners() throws {
        let driver = try AppDriver.open(.manor())
        driver.tap("Whole Grid")
        let first = driver.square("Ada, Library"), last = driver.square("Bell, Hall")
        XCTAssertTrue(last.waitForExistence(timeout: 4))
        let places = ["Names", "Icons"].map { driver.app.buttons[$0].firstMatch.frame }
        for labels in ["Icons", "Names"] {
            driver.tap(labels)
            XCTAssertEqual(["Names", "Icons"].map { driver.app.buttons[$0].firstMatch.frame }, places, "they stay under the finger")
            for control in ["Names", "Icons", "Clues", "Matches", "Notes", "Select People and Rooms", "Highlight", "What Taps Do"] {
                let button = driver.app.buttons[control].firstMatch
                XCTAssertTrue(button.isHittable, control)
                let frame = button.frame
                XCTAssertLessThanOrEqual(frame.maxY, last.frame.maxY + 1, "\(control) is not under the grid")
                XCTAssertTrue(frame.minX > last.frame.maxX || (frame.maxX < first.frame.minX && frame.maxY < first.frame.minY),
                              "\(control) is in a corner")
                XCTAssertGreaterThanOrEqual(min(frame.width, frame.height), 40.9, control)
            }
        }
        XCTAssertTrue(driver.app.buttons["Section to the Right"].exists || driver.app.buttons["Next Section"].exists)
    }

    /// From the top: clue, grid, controls. The arrows are at the right, beside two rows of three.
    func testTheControlsAreAtTheBottomInTheirOrder() throws {
        let driver = try AppDriver.open(.manor())
        func frame(_ label: String) -> CGRect { driver.app.buttons[label].firstMatch.frame }
        let squares = driver.app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Ada, '")).firstMatch.frame
        XCTAssertLessThan(frame("Next Clue").maxY, squares.minY)
        XCTAssertLessThan(frame("All Clues").maxY, squares.minY)
        XCTAssertEqual(frame("All Clues").midY, frame("Next Clue").midY, accuracy: 1)
        XCTAssertLessThanOrEqual(frame("All Clues").maxX, frame("Previous Clue").minX + 0.5)
        XCTAssertGreaterThan(frame("Next Clue").maxX, driver.app.frame.width - 20, "at the right, for the thumb")
        XCTAssertGreaterThan(frame("Next Clue").minY, frame("Clue 3 done").maxY - 0.5)
        let rows = [["Whole Grid", "Clues", "Matches"], ["Notes", "Highlight", "What Taps Do"]].map { $0.map(frame) }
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
        XCTAssertFalse(driver.app.buttons["Rest of the Clue"].exists)
        XCTAssertEqual(driver.app.buttons["Dot and Library"].frame.midY, driver.app.buttons["Library and Cherry"].frame.midY,
                       accuracy: 1, "side by side")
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
        XCTAssertGreaterThanOrEqual(driver.app.buttons["What Taps Do"].frame.height, 43.9)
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

    /// The largest whole grid is larger than the screen: a drag slides it,
    /// marks nothing, and the arrows bring a section into view.
    func testALargeWholeGridSlides() throws {
        var seed = PuzzleSeed.garden()
        seed.clues = []
        seed.categories = ["A", "B", "C", "D", "E", "F"].map { letter in
            PuzzleSeed.Category(name: "Group \(letter)", items: (1...8).map { "\(letter)\($0)" })
        }
        let driver = try AppDriver.open(seed)
        driver.tap("Whole Grid")
        driver.tap("Names")
        let before = driver.square("A3, B8").frame.minX
        driver.square("A3, B8").press(forDuration: 0.05, thenDragTo: driver.square("A3, B2"))
        XCTAssertLessThan(driver.square("A3, B8").frame.minX, before - 40, "the squares moved")
        XCTAssertFalse(driver.app.buttons.matching(NSPredicate(format: "value == 'cross' OR value == 'match'"))
            .firstMatch.exists, "nothing was marked")
        for _ in 0..<4 { driver.tap("Section to the Right") }
        driver.tap("A2, F2")
        driver.check("A2, F2", is: "cross")
    }

    func testTheLargestTextPlaysTheWholeGridToo() throws {
        let driver = try AppDriver.open(.garden(), largestText: true)
        driver.tap("Whole Grid")
        for control in ["Names", "Icons", "Section to the Right", "Highlight", "What Taps Do"] {
            XCTAssertTrue(driver.app.buttons[control].waitForExistence(timeout: 4), control)
            XCTAssertTrue(driver.app.buttons[control].isHittable, control)
        }
        driver.tap("Ada, Library")
        driver.check("Ada, Library", is: "cross")
        driver.tap("Section to the Right")
        driver.tap("Select People and Cakes")
        XCTAssertTrue(driver.app.buttons["Whole Grid"].waitForExistence(timeout: 4))
        XCTAssertTrue(driver.square("Ada, Lemon").exists)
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
        driver.choose("Match", from: "What Taps Do")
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
