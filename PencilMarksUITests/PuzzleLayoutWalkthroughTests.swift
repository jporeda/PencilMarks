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
        driver.tap("Whole Grid")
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
        driver.tap("Whole Grid")
        driver.zoom(to: "People and Rooms")
        XCTAssertTrue(titles.waitForExistence(timeout: 10))
        XCTAssertFalse(titles.isSelected, "the choice is kept")
        titles.tap()
        XCTAssertEqual(square.frame, with)
    }

    /// From the top: clue, the section's name with Whole Grid, grid, controls with the arrows at the right.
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
        let whole = frame("Whole Grid"), name = driver.app.staticTexts["People and Rooms"].firstMatch.frame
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
