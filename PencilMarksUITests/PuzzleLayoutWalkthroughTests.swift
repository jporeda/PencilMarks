// Checks where things are on the puzzle screen in the running app: one
// section's corner, the controls, the title bar, and what must fit.

import XCTest

@MainActor
final class PuzzleLayoutWalkthroughTests: XCTestCase {
    override func setUp() async throws { continueAfterFailure = false }

    /// Icons always show beside one section. One button adds the names, and stays where it is.
    func testOneSectionShowsOrHidesNames() throws {
        let driver = try AppDriver.open(.manor()), names = driver.labelSwitch("Names"), titles = driver.app.buttons["Category Titles"]
        XCTAssertEqual(names.value as? String, "On")
        XCTAssertFalse(driver.app.descendants(matching: .any)["Names or Icons"].exists)
        let square = driver.square("Ada, Library"), before = square.frame, place = names.frame
        XCTAssertGreaterThanOrEqual(min(place.width, place.height), 43.9)
        XCTAssertLessThanOrEqual(place.maxX, before.minX + 0.5)
        XCTAssertLessThanOrEqual(place.maxY, before.minY + 0.5)
        names.tap()
        XCTAssertEqual(names.value as? String, "Off")
        XCTAssertGreaterThan(square.frame.width, before.width, "the names' room goes to the squares")
        XCTAssertEqual(names.frame, place, "the button stays under the finger")
        titles.tap()
        XCTAssertEqual(names.frame, place)
        titles.tap()
        driver.tap("Zoom Out")
        XCTAssertTrue(driver.labelSwitch("Titles").waitForExistence(timeout: 10), "the whole grid has its own choice")
        driver.zoom(to: "People and Rooms")
        XCTAssertTrue(names.waitForExistence(timeout: 10))
        XCTAssertEqual(names.value as? String, "Off")
        names.tap()
        XCTAssertEqual(names.value as? String, "On")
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
        driver.tap("Zoom Out")
        driver.zoom(to: "People and Rooms")
        XCTAssertTrue(titles.waitForExistence(timeout: 10))
        XCTAssertFalse(titles.isSelected, "the choice is kept")
        titles.tap()
        XCTAssertEqual(square.frame, with)
    }

    /// From the top: clue, the section's name with Zoom Out, grid, controls with the arrows at the right.
    func testTheControlsAreAtTheBottomInTheirOrder() throws {
        let driver = try AppDriver.open(.manor())
        func frame(_ label: String) -> CGRect { driver.button(startingWith: label).firstMatch.frame }
        let squares = driver.app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Ada, '")).firstMatch.frame
        XCTAssertLessThan(frame("Next Clue").maxY, squares.minY)
        XCTAssertLessThan(frame("All Clues").maxY, squares.minY)
        XCTAssertEqual(frame("All Clues").midY, frame("Next Clue").midY, accuracy: 1)
        XCTAssertLessThanOrEqual(frame("All Clues").maxX, frame("Previous Clue").minX + 0.5)
        XCTAssertGreaterThan(frame("Next Clue").maxX, driver.app.frame.width - 20, "at the right, for the thumb")
        XCTAssertEqual(frame("Next Clue").midY, frame("Clue 3 done").midY, accuracy: 1, "one row under the clue")
        XCTAssertLessThan(frame("Clue 3 done").minX, 20, "at the left of it")
        XCTAssertFalse(driver.app.buttons["What Taps Do"].exists, "taps do everything in turn here")
        let whole = frame("Zoom Out"), name = driver.app.staticTexts["People and Rooms"].firstMatch.frame
        XCTAssertLessThan(whole.maxY, squares.minY)
        XCTAssertEqual(whole.midY, name.midY, accuracy: 1, "in the bar with the section's name")
        XCTAssertEqual(whole.height, name.height, accuracy: 1, "as high as the row")
        XCTAssertGreaterThan(whole.maxX, driver.app.frame.width - 20)
        let rows = [["Clues", "Matches", "Notes"], ["Highlight", "Undo", "Category Titles"]].map { $0.map(frame) }
        for row in rows {
            for (left, right) in zip(row, row.dropFirst()) {
                XCTAssertEqual(right.minX - left.maxX, 4, accuracy: 0.6, "no place is empty")
                XCTAssertEqual(left.minY, right.minY, accuracy: 1)
            }
            for (button, first) in zip(row, rows[0]) {
                XCTAssertGreaterThanOrEqual(min(button.width, button.height), 43.9)
                XCTAssertEqual(button.minX, first.minX, accuracy: 0.6)
                XCTAssertEqual(button.width, first.width, accuracy: 0.6)
            }
        }
        // The arrows take all that is left.
        let (left, up, down, right) = (frame("Section to the Left"), frame("Section Above"), frame("Section Below"), frame("Section to the Right"))
        for arrow in [left, right] {
            XCTAssertEqual(arrow.minY, rows[0][0].minY, accuracy: 0.6)
            XCTAssertEqual(arrow.maxY, rows[1][0].maxY, accuracy: 0.6)
            XCTAssertGreaterThanOrEqual(arrow.width, 44)
        }
        XCTAssertEqual(left.minX - rows[0][2].maxX, 4, accuracy: 0.6)
        XCTAssertEqual(up.minX - left.maxX, 4, accuracy: 0.6)
        XCTAssertEqual(right.minX - up.maxX, 4, accuracy: 0.6)
        XCTAssertGreaterThan(up.width, rows[0][0].width)
        XCTAssertEqual(up.minX, down.minX, accuracy: 0.6)
        XCTAssertEqual(up.width, down.width, accuracy: 0.6)
        XCTAssertEqual(down.maxY, left.maxY, accuracy: 0.6)
        XCTAssertGreaterThan(rows[0][0].minY, squares.maxY)
        XCTAssertLessThanOrEqual(right.maxX, driver.app.frame.maxX)
    }

    /// A column narrower than its word breaks the word inside.
    func testNoWordInTheMatchesTableBreaks() throws {
        let driver = try AppDriver.open(.manor())
        driver.tap("Matches")
        let cell = driver.app.buttons["Cy, Things"]
        XCTAssertTrue(cell.waitForExistence(timeout: 10))
        // With so few names the letters are never smaller than this.
        let word = ("Lantern" as NSString).size(withAttributes: [.font: UIFont.systemFont(ofSize: 13)])
        XCTAssertGreaterThanOrEqual(cell.frame.width, word.width)
    }

    /// Matches opens a page of its own, whose buttons and arrows change the category at the side of the table.
    func testMatchesOpensATableThatEachCategoryCanLead() throws {
        let driver = try AppDriver.open(.manor()), app = driver.app
        driver.tap("Matches")
        let match = app.buttons["Cy, Things"]
        XCTAssertTrue(match.waitForExistence(timeout: 10))
        let names = ["People", "Rooms", "Things", "Cakes"], buttons = names.map { app.buttons[$0].frame }
        XCTAssertTrue(app.buttons["People"].isSelected)
        for button in buttons {
            XCTAssertEqual(button.width, buttons[0].width, accuracy: 1)
            XCTAssertGreaterThanOrEqual(button.height, 43.5)
        }
        XCTAssertEqual(buttons[0].minY, buttons[1].minY, accuracy: 1)
        XCTAssertGreaterThan(buttons[2].minY, buttons[0].maxY, "two and two")
        XCTAssertEqual(match.value as? String, "Lantern")
        XCTAssertEqual(app.buttons["Ada, Rooms"].value as? String, "no match yet")
        let steps = ["Previous Category", "Return", "Next Category"], places = steps.map { app.buttons[$0].frame }
        for (left, right) in zip(places, places.dropFirst()) {
            XCTAssertLessThan(left.maxX, right.minX)
            XCTAssertEqual(left.midY, right.midY, accuracy: 1, "in one row")
        }
        // The table fills the page, all of it in view.
        let last = app.buttons["Alexandra Montgomery, Cakes"].frame
        XCTAssertGreaterThan(last.maxY, places[1].minY - 60)
        XCTAssertLessThanOrEqual(last.maxY, places[1].minY)
        XCTAssertLessThanOrEqual(last.maxX, app.frame.maxX)
        XCTAssertEqual(last.width, match.frame.width, accuracy: 1, "every place has one size")
        XCTAssertEqual(last.height, match.frame.height, accuracy: 1)
        XCTAssertEqual(app.buttons["Next Category"].value as? String, "Rooms")
        driver.tap("Previous Category")
        XCTAssertTrue(app.buttons["Cakes"].isSelected)
        XCTAssertTrue(app.buttons["Lemon, People"].exists)
        driver.tap("Things")
        XCTAssertEqual(app.buttons["Lantern, People"].value as? String, "Cy", "the same match from the other side")
        XCTAssertEqual(steps.map { app.buttons[$0].frame }, places, "no button moves")
        XCTAssertEqual(names.map { app.buttons[$0].frame }, buttons)
        // A place without a match opens its section, and the page is at its first category the next time.
        app.buttons["Map, Cakes"].tap()
        XCTAssertTrue(driver.square("Lemon, Map").waitForExistence(timeout: 10))
        driver.tap("Matches")
        XCTAssertTrue(app.buttons["People"].waitForExistence(timeout: 10) && app.buttons["People"].isSelected)
        driver.tap("Return")
        XCTAssertTrue(driver.square("Lemon, Map").waitForExistence(timeout: 10))
        XCTAssertTrue(app.buttons["Clues"].isSelected)
    }

    func testAMatchTappedFromTheWholeGridStaysThere() throws {
        let driver = try AppDriver.open(.manor())
        driver.tap("Zoom Out")
        driver.tap("Matches")
        driver.tap("Cy, Things")
        XCTAssertTrue(driver.app.buttons["Zoom"].waitForExistence(timeout: 10))
        XCTAssertTrue(driver.square("Cy, Lantern").isHittable)
    }

    func testAPuzzleWithoutCluesOffersToAddThem() throws {
        var seed = PuzzleSeed.garden()
        seed.clues = []
        let driver = try AppDriver.open(seed)
        XCTAssertTrue(driver.app.buttons["Clues"].isSelected)
        for button in ["Type Clues", "Paste Clues"] { XCTAssertTrue(driver.app.buttons[button].waitForExistence(timeout: 10)) }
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
        XCTAssertGreaterThanOrEqual(driver.app.buttons["Undo"].frame.height, 43.9)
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
            if !isLargest { driver.checkSays("Undo brings them back.") }
            driver.tap("Cancel")
        }
    }
}
