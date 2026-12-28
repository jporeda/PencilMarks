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
        for isLargest in AppDriver.textSizes {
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
    /// open section, and only Zoom leaves the whole grid.
    func testTheWholeGridIsPlayedAndZoomGoesToASection() throws {
        let driver = try AppDriver.open(.garden())
        driver.tap("Whole Grid")
        XCTAssertFalse(driver.app.buttons["Whole Grid"].exists, "Zoom is in its place")
        XCTAssertTrue(driver.app.buttons["Zoom in on People and Rooms"].waitForExistence(timeout: 4))
        for control in ["Clues", "Matches", "Notes", "Highlight", "What Taps Do", "All Clues", "Next Clue"] {
            XCTAssertTrue(driver.app.buttons[control].firstMatch.isHittable, control)
        }
        driver.tap("Ada, Library")
        driver.check("Ada, Library", is: "cross")
        driver.tap("Ada, Library")
        driver.check("Ada, Library", is: "match")
        driver.tap("Section to the Right")
        XCTAssertTrue(driver.app.buttons["Zoom in on People and Cakes"].waitForExistence(timeout: 4))
        driver.tap("Lemon, Library")
        XCTAssertTrue(driver.app.buttons["Zoom in on Cakes and Rooms"].waitForExistence(timeout: 4),
                      "the section of the last mark is the open one")
        XCTAssertTrue(driver.square("Ada, Library").exists, "marking doesn't leave the whole grid")
        driver.tap("Zoom in on Cakes and Rooms")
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
        for isLargest in AppDriver.textSizes {
            let driver = try AppDriver.open(.manorWithProperties(), largestText: isLargest)
            driver.tap("Dot")
            driver.checkSays("2 clues mention Dot")
            XCTAssertFalse(driver.button(startingWith: "Show All").exists)
            XCTAssertFalse(driver.app.buttons["Clue 1: Cy goes with Lantern."].exists)
            driver.value(of: "Age", is: "Not filled in")
            driver.tap("Eye color")
            driver.checkSays("Changes stay in this puzzle.")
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

    func testANameWithoutPropertiesSaysWhy() throws {
        let loose = try AppDriver.open(.garden())
        loose.tap("Ada")
        loose.checkSays("This puzzle is not in a series")
        loose.checkSays("1 clue mentions Ada")

        let driver = try AppDriver.open(.manor())
        driver.tap("Ada")
        driver.checkSays("People has no properties yet.")
        driver.checkSays("No clues mention Ada")
        XCTAssertFalse(driver.app.buttons["Add Properties"].exists, "properties are added in the series")
        driver.tap("Edit Item")
        XCTAssertFalse(driver.app.buttons["Delete Item"].exists)
        driver.tap("Cancel")
        driver.checkSays("No clues mention Ada")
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
        driver.tap("Cross Out 6 Squares")
        for names in ["Ben, Library", "Ben, Cellar", "Ada, Kitchen", "Alexandra Montgomery, Kitchen"] {
            driver.check(names, is: "cross")
        }
        driver.check("Ada, Library", is: "blank")
        XCTAssertFalse(driver.app.buttons["Cross Out"].isEnabled, "nothing is left to cross out")
        // The whole grid has the button too, and no message takes the clue's place.
        driver.tap("Ada, Library")
        driver.tap("Whole Grid")
        driver.tap("Cross Out 4 Squares")
        driver.check("Ada, Attic", is: "cross")
        XCTAssertTrue(driver.app.buttons["Next Clue"].isHittable)
    }

    /// Opens at the people, and goes round the categories with the arrows beside Return.
    func testTheCategoryPageShowsOneCategoryAtATime() throws {
        let driver = try AppDriver.open(.manorWithProperties()), app = driver.app
        driver.tap("View Category")
        driver.checkSays("People")
        driver.checkSays("1 of 4")
        driver.checkSays("34")
        let names = ["Previous Category", "Return", "Next Category"], places = names.map { app.buttons[$0].frame }
        for (left, right) in zip(places, places.dropFirst()) {
            XCTAssertEqual(left.midY, right.midY, accuracy: 1, "in one row")
            XCTAssertLessThan(left.maxX, right.minX)
        }
        XCTAssertGreaterThan(places[1].minY, app.frame.height * 0.8)
        driver.tap("Next Category")
        driver.checkSays("2 of 4")
        XCTAssertTrue(app.staticTexts["Rooms"].exists)
        // Rooms has no values, so its five items share the whole page.
        let rooms = ["Library", "Kitchen", "Attic", "Cellar", "Hall"].compactMap { room in
            // The grid behind the page has buttons with these names too, which are narrow.
            app.buttons.matching(NSPredicate(format: "label == %@", room)).allElementsBoundByIndex.map(\.frame).max { $0.width < $1.width }
        }
        XCTAssertGreaterThan(rooms.map(\.height).reduce(0, +), app.frame.height * 0.5)
        XCTAssertLessThan(rooms.map(\.maxY).max() ?? .infinity, places[0].minY)
        driver.tap("Previous Category")
        driver.tap("Previous Category")
        driver.checkSays("4 of 4")
        XCTAssertEqual(names.map { app.buttons[$0].frame }, places, "no button moves")
        driver.tap("Return")
        driver.tap("Whole Grid")
        driver.tap("View Category")
        driver.checkSays("1 of 4")
        driver.tap("Return")
        XCTAssertTrue(driver.square("Ada, Library").isHittable)
    }

    /// An item opens from the Category page, and what is saved shows there and on the grid.
    func testAnItemIsEditedFromTheCategoryPage() throws {
        let driver = try AppDriver.open(.manorWithProperties())
        driver.tap("View Category")
        driver.app.buttons["Ada, Age, 34"].firstMatch.tap()
        driver.checkSays("Changes stay in this puzzle.")
        XCTAssertFalse(driver.app.buttons["Delete Item"].exists)
        driver.type("h", into: "Item name")
        driver.tap("Save")
        // The letter goes where the tap put the cursor, before the name or after it.
        let changed = driver.app.buttons.matching(NSPredicate(format: "label IN {'hAda, Age, 34', 'Adah, Age, 34'}")).firstMatch
        XCTAssertTrue(changed.waitForExistence(timeout: 4), driver.onScreen)
        let name = changed.label.replacingOccurrences(of: ", Age, 34", with: "")
        driver.tap("Return")
        XCTAssertTrue(driver.square("\(name), Library").exists)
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
        driver.checkSays("Clue 2 of 4")
        XCTAssertFalse(driver.app.buttons["Previous Clue"].isEnabled, "a done clue isn't shown above the grid")
        driver.tap("Next Clue")
        driver.checkSays("Clue 3 of 4")
        driver.tap("Cy and Lemon")
        // The squares are the new section's, not only the name above them.
        driver.tap("Cy, Lemon")
        driver.check("Cy, Lemon", is: "cross")
        driver.checkSays("People and Cakes")
        driver.tap("Previous Clue")
        driver.checkSays("Clue 2 of 4")
        for number in 2...4 { driver.tap("Clue \(number) done") }
        driver.checkSays("Every clue is done.")
        driver.tap("Whole Grid")
        driver.checkSays("Every clue is done.")
        // All Clues has them all, and one made not done again comes back.
        driver.tap("All Clues")
        driver.checkSays("Clue 1: Ada does not go with Attic.")
        driver.tap("Set clue 3 to not done")
        driver.tap("Back to Grid")
        driver.checkSays("Clue 3 of 4")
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
        driver.tap("Section to the Right")
        driver.tap("Zoom in on People and Cakes")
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
        driver.tap("Section Below")
        driver.tap("Zoom in on Cakes and Rooms")
        XCTAssertTrue(driver.square("Lemon, Library").waitForExistence(timeout: 4))
        XCTAssertFalse(driver.app.buttons["Section to the Right"].isEnabled, "the staircase ends here")
        XCTAssertFalse(driver.app.buttons["Section Below"].isEnabled)
        for (arrow, square) in [("Section Above", "Ada, Library"), ("Section to the Right", "Ada, Lemon"),
                                ("Section to the Left", "Ada, Library"), ("Section Below", "Lemon, Library")] {
            driver.tap(arrow)
            XCTAssertTrue(driver.square(square).waitForExistence(timeout: 4), arrow)
        }
    }

    /// The clue box is as high as the largest clue, for every clue, and shows all of each.
    func testTheClueBoxFitsTheLargestClue() throws {
        let driver = try AppDriver.open(.manor()), app = driver.app
        let last = app.buttons["All Clues"].frame
        var least = CGFloat.infinity
        while app.buttons["Previous Clue"].isEnabled { driver.tap("Previous Clue") }
        // The first is done, so it isn't shown here.
        for number in 2...5 {
            let words = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "Clue \(number) of 5")).firstMatch
            XCTAssertTrue(words.waitForExistence(timeout: 4))
            XCTAssertEqual(app.buttons["All Clues"].frame, last, "the box keeps its height at clue \(number)")
            XCTAssertFalse(app.buttons["Rest of the Clue"].exists, "clue \(number) shows whole")
            let pairs = app.buttons.matching(NSPredicate(format: "label CONTAINS ' and ' AND label != 'Zoom in on People and Rooms'"))
            let bottom = ([words.frame.maxY] + pairs.allElementsBoundByIndex.map(\.frame).filter { $0.maxY <= last.minY + 1 }.map(\.maxY)).max()!
            least = min(least, last.minY - bottom)
            if number < 5 { driver.tap("Next Clue") }
        }
        XCTAssertLessThan(least, 5, "no more room than the largest clue takes")
    }

    /// Three lines at first; the home screen's options change it.
    func testAClueScrollsAfterTheChosenLines() throws {
        var seed = PuzzleSeed.garden()
        seed.clues = [Array(repeating: "Ada was never in the Library after dark.", count: 6).joined(separator: " ")]
        let driver = try AppDriver.open(seed), app = driver.app
        let words = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Clue 1 of 1'")).firstMatch
        XCTAssertTrue(app.buttons["Rest of the Clue"].waitForExistence(timeout: 4))
        let top = words.frame.minY, usual = app.buttons["All Clues"].frame.minY - top
        XCTAssertEqual(usual, 72, accuracy: 6, "three lines")
        driver.goBack()
        driver.tap("Options")
        XCTAssertTrue(app.staticTexts["Clue Lines Before Scrolling"].waitForExistence(timeout: 4), "says what the lines are")
        app.buttons["5 Lines"].tap()
        driver.openPuzzle("Garden Party")
        XCTAssertTrue(words.waitForExistence(timeout: 4))
        XCTAssertEqual(app.buttons["All Clues"].frame.minY - words.frame.minY, usual + 41, accuracy: 5, "two lines more")
    }

    /// Marks say nothing on screen. Only what ends the puzzle does, over the clue box.
    func testMarksShowNoMessages() throws {
        let driver = try AppDriver.open(.manor()), app = driver.app
        for isWhole in [false, true] {
            if isWhole { driver.tap("Whole Grid") }
            let square = driver.square("Ada, Library")
            XCTAssertTrue(square.waitForExistence(timeout: 4))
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

    /// The names beside the grid are small, and iOS gives small buttons a larger area to
    /// tap. It must not reach over the squares: each touch there marks one.
    func testSquaresBesideTheNamesTakeTheirOwnTaps() throws {
        let driver = try AppDriver.open(.manor())
        driver.tap("Whole Grid")
        for labels in ["Icons", "Names"] {
            driver.tap(labels)
            for square in ["Ada, Library", "Dot, Library", "Ada, Hall", "Bell, Library"] {
                let before = driver.square(square).value as? String
                let frame = driver.square(square).frame
                // Near the edge by the names, where a finger often lands.
                driver.app.coordinate(withNormalizedOffset: .zero)
                    .withOffset(CGVector(dx: frame.minX + 3, dy: frame.minY + 3)).tap()
                let changed = expectation(for: NSPredicate { _, _ in driver.square(square).value as? String != before }, evaluatedWith: nil)
                XCTAssertEqual(XCTWaiter().wait(for: [changed], timeout: 4), .completed,
                               "\(square) isn't marked with \(labels) on. \(driver.onScreen)")
            }
        }
        // The names themselves still open their page.
        driver.app.buttons["Ada"].firstMatch.tap()
        XCTAssertTrue(driver.app.buttons["Back to Grid"].waitForExistence(timeout: 4), "a name opens its page")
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
            for (label, place) in zip(["Names", "Icons"], places) where label == labels {
                XCTAssertTrue(driver.app.buttons[label].firstMatch.frame.contains(CGPoint(x: place.midX, y: place.midY)),
                              "\(label) stays under the finger")
            }
            for control in ["Names", "Icons", "Clues", "Matches", "Notes", "Zoom in on People and Rooms", "Highlight", "What Taps Do",
                            "View Category", "Cross Out"] {
                let button = control == "Cross Out" ? driver.button(startingWith: control) : driver.app.buttons[control].firstMatch
                XCTAssertTrue(button.exists, control)
                let frame = button.frame
                XCTAssertLessThanOrEqual(frame.maxY, last.frame.maxY + 1, "\(control) is not under the grid")
                XCTAssertTrue(frame.minX > last.frame.maxX || (frame.maxX < first.frame.minX && frame.maxY < first.frame.minY),
                              "\(control) is in a corner")
                // The grid's size comes first, which leaves a little under 44 with names beside it.
                XCTAssertGreaterThanOrEqual(frame.width, 42.5, control)
                XCTAssertGreaterThanOrEqual(frame.height, 42.5, control)
            }
        }
        for arrow in ["Section Above", "Section Below", "Section to the Left", "Section to the Right"] {
            XCTAssertTrue(driver.app.buttons[arrow].exists, "all four arrows are there")
        }
        // Everything is nearest the thumb, and Zoom beside it.
        let tool = driver.app.buttons["What Taps Do"].firstMatch.frame
        let zoom = driver.app.buttons["Zoom in on People and Rooms"].firstMatch.frame
        XCTAssertTrue(tool.minY > zoom.maxY - 1 || tool.minX > zoom.maxX - 1)
    }

    /// One section shows names or icons, with a switch that is remembered.
    func testOneSectionSwitchesBetweenNamesAndIcons() throws {
        let driver = try AppDriver.open(.manor())
        let labels = driver.app.descendants(matching: .any).matching(NSPredicate(format: "label == 'Names or Icons'")).firstMatch
        XCTAssertEqual(labels.value as? String, "Names")
        let square = driver.square("Ada, Library"), before = square.frame, place = labels.frame
        XCTAssertGreaterThanOrEqual(min(place.width, place.height), 39.9)
        // The two used least are in the corner over the side names, which the grid leaves empty.
        for corner in [place, driver.app.buttons["Highlight"].firstMatch.frame] {
            XCTAssertLessThanOrEqual(corner.maxX, before.minX + 0.5)
            XCTAssertLessThanOrEqual(corner.maxY, before.minY + 0.5)
        }
        // The same place switches there and back.
        labels.tap()
        XCTAssertEqual(labels.value as? String, "Icons")
        XCTAssertGreaterThan(square.frame.width, before.width, "the names' room goes to the squares")
        XCTAssertTrue(labels.frame.intersects(place), "the switch stays in the corner")
        XCTAssertGreaterThanOrEqual(min(labels.frame.width, labels.frame.height), 30)
        XCTAssertTrue(driver.app.buttons["Highlight"].firstMatch.isHittable)
        XCTAssertGreaterThan(driver.app.buttons["Highlight"].firstMatch.frame.minY, square.frame.maxY, "at the bottom now")
        driver.tap("Whole Grid")
        XCTAssertFalse(driver.app.buttons["Icons"].firstMatch.isSelected, "the whole grid has its own choice")
        driver.tap("Zoom in on People and Rooms")
        XCTAssertTrue(labels.waitForExistence(timeout: 4))
        XCTAssertEqual(labels.value as? String, "Icons")
        labels.tap()
        XCTAssertEqual(labels.value as? String, "Names")
        XCTAssertEqual(square.frame.width, before.width, accuracy: 0.5)
    }

    /// One section has its categories at its edges, until that is switched off.
    func testOneSectionShowsItsCategories() throws {
        let driver = try AppDriver.open(.manor()), titles = driver.app.buttons["Category Titles"], square = driver.square("Ada, Library")
        XCTAssertTrue(titles.isSelected)
        let with = square.frame
        titles.tap()
        XCTAssertFalse(titles.isSelected)
        XCTAssertLessThan(square.frame.minX, with.minX, "the titles' room goes to the squares")
        driver.tap("Whole Grid")
        driver.tap("Zoom in on People and Rooms")
        XCTAssertTrue(titles.waitForExistence(timeout: 4))
        XCTAssertFalse(titles.isSelected, "the choice is kept")
        titles.tap()
        XCTAssertEqual(square.frame, with)
    }

    /// From the top: clue, grid, controls. The arrows are at the right, with buttons around the upper one.
    func testTheControlsAreAtTheBottomInTheirOrder() throws {
        let driver = try AppDriver.open(.manor())
        func frame(_ label: String) -> CGRect { driver.button(startingWith: label).firstMatch.frame }
        let squares = driver.app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Ada, '")).firstMatch.frame
        XCTAssertLessThan(frame("Next Clue").maxY, squares.minY)
        XCTAssertLessThan(frame("All Clues").maxY, squares.minY)
        XCTAssertEqual(frame("All Clues").midY, frame("Next Clue").midY, accuracy: 1)
        XCTAssertLessThanOrEqual(frame("All Clues").maxX, frame("Previous Clue").minX + 0.5)
        XCTAssertGreaterThan(frame("Next Clue").maxX, driver.app.frame.width - 20, "at the right, for the thumb")
        XCTAssertGreaterThan(frame("Next Clue").minY, frame("Clue 3 done").maxY - 0.5)
        let up = "Section Above", others = ["Section to the Left", "Section Below", "Section to the Right"]
        let rows = [["Clues", "Matches", "Notes", "View Category", up, "Whole Grid"], ["What Taps Do", "Cross Out", "Category Titles"] + others].map { $0.map(frame) }
        for row in rows {
            for (left, right) in zip(row, row.dropFirst()) {
                XCTAssertLessThanOrEqual(left.maxX, right.minX + 0.5)
                XCTAssertLessThanOrEqual(right.minX - left.maxX, 7, "no space is empty")
                XCTAssertEqual(left.minY, right.minY, accuracy: 1)
            }
            for button in row { XCTAssertGreaterThanOrEqual(min(button.width, button.height), 43.9) }
            XCTAssertEqual(row.last?.maxX ?? 0, rows[0][5].maxX, accuracy: 1)
            XCTAssertEqual(row[0].minX, rows[0][0].minX, accuracy: 1)
        }
        XCTAssertEqual(frame(up).midX, frame("Section Below").midX, accuracy: 1, "like the arrows of a keyboard")
        for arrow in others + [up] {
            XCTAssertEqual(frame(arrow).width, frame(up).width, accuracy: 0.5, "all of one size")
        }
        XCTAssertGreaterThan(rows[0][0].minY, squares.maxY)
        XCTAssertLessThanOrEqual(rows[0][0].maxY, rows[1][0].minY + 0.5)
        XCTAssertLessThanOrEqual(rows[1][4].maxX, driver.app.frame.maxX)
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

    /// The largest puzzles leave the clue little room; its buttons are in view, or one tap away on a small phone.
    func testCluesButtonsAreAtMostOneTapAwayInALargePuzzle() throws {
        var seed = PuzzleSeed.garden()
        let more = (1...4).map { ["\($0)E", "\($0)F", "\($0)G", "\($0)H"] }
        for index in seed.categories.indices { seed.categories[index].items += more[index] }
        for letter in ["K", "L", "M"] {
            seed.categories.append(PuzzleSeed.Category(name: "Group \(letter)", items: (1...8).map { "\(letter)\($0)" }))
        }
        seed.reading = 3
        let driver = try AppDriver.open(seed)
        let button = driver.app.buttons["Library and Lemon"], rest = driver.app.buttons["Rest of the Clue"]
        XCTAssertTrue(button.waitForExistence(timeout: 4))
        if rest.exists {
            rest.tap()
            XCTAssertTrue(driver.app.buttons["Start of the Clue"].waitForExistence(timeout: 4))
        }
        XCTAssertLessThanOrEqual(button.frame.maxY, driver.app.buttons["All Clues"].frame.minY + 0.5)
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

    func testTheMapOfASlidingGridOpensASection() throws {
        var seed = PuzzleSeed.garden()
        seed.clues = []
        seed.categories = ["A", "B", "C", "D", "E", "F"].map { letter in
            PuzzleSeed.Category(name: "Group \(letter)", items: (1...8).map { "\(letter)\($0)" })
        }
        let driver = try AppDriver.open(seed), app = driver.app
        driver.tap("Whole Grid")
        XCTAssertTrue(app.buttons["Section to the Right"].waitForExistence(timeout: 4))
        let first = app.buttons["Section Above"].isEnabled || app.buttons["Section to the Left"].isEnabled
        XCTAssertFalse(first, "it starts at the first section")
        // To the middle of the staircase's edge, where the place to the right and below is empty.
        for step in ["Section to the Right", "Section Below", "Section to the Right", "Section Below"] { driver.tap(step) }
        // The arrows slide no further than they need to, so a finger does.
        for _ in 0..<2 {
            app.coordinate(withNormalizedOffset: CGVector(dx: 0.8, dy: 0.6))
                .press(forDuration: 0.05, thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: 0.45, dy: 0.42)))
        }
        let map = app.descendants(matching: .any).matching(NSPredicate(format: "label == 'Map of the grid'"))
            .allElementsBoundByIndex.first { app.frame.insetBy(dx: 20, dy: 60).contains(CGPoint(x: $0.frame.minX + 30, y: $0.frame.minY + 30)) }
        let shown = try XCTUnwrap(map, "a map is in the empty corner")
        // The first section is at the map's top left.
        shown.coordinate(withNormalizedOffset: CGVector(dx: 0.12, dy: 0.12)).tap()
        XCTAssertTrue(app.buttons["Section Above"].waitForExistence(timeout: 4))
        let isBack = expectation(for: NSPredicate(format: "enabled == false"), evaluatedWith: app.buttons["Section Above"])
        wait(for: [isBack], timeout: 4)
        XCTAssertFalse(app.buttons["Section to the Left"].isEnabled, "the map opened the first section")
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

    /// At the largest text eight rows don't fit most phones, so a drag up and down moves the squares.
    func testScrollingALargeGridMarksNothing() throws {
        var seed = PuzzleSeed.garden()
        seed.clues = []
        seed.categories = ["A", "B", "C"].map { letter in
            PuzzleSeed.Category(name: "Group \(letter)", items: (1...8).map { "\(letter)\($0)" })
        }
        let driver = try AppDriver.open(seed, largestText: true)
        // The tallest phones have room for all eight.
        if driver.square("A8, B2").frame.maxY <= driver.app.buttons["What Taps Do"].frame.minY { return }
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
        driver.tap("Zoom in on People and Cakes")
        XCTAssertTrue(driver.app.buttons["Whole Grid"].waitForExistence(timeout: 4))
        XCTAssertTrue(driver.square("Ada, Lemon").exists)
    }

    func testTheTitleBarHasEverything() throws {
        for isLargest in AppDriver.textSizes {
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
