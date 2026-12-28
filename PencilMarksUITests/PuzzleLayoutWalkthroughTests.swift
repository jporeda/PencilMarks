// Checks where things are on the puzzle screen in the running app: one
// section's corner, the controls, the title bar, and what must fit.

import XCTest

@MainActor
final class PuzzleLayoutWalkthroughTests: XCTestCase {
    override func setUp() async throws { continueAfterFailure = false }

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
        XCTAssertTrue(driver.app.buttons["Titles"].waitForExistence(timeout: 10), "the whole grid has its own choice")
        driver.zoom(to: "People and Rooms")
        XCTAssertTrue(labels.waitForExistence(timeout: 10))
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
        driver.zoom(to: "People and Rooms")
        XCTAssertTrue(titles.waitForExistence(timeout: 10))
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
        XCTAssertEqual(frame("Next Clue").midY, frame("Clue 3 done").midY, accuracy: 1, "one row under the clue")
        XCTAssertLessThan(frame("Clue 3 done").minX, 20, "at the left of it")
        let up = "Section Above", others = ["Section to the Left", "Section Below", "Section to the Right"]
        let rows = [["Clues", "Matches", "Notes", up, "Whole Grid"], ["What Taps Do", "Category Titles"] + others].map { $0.map(frame) }
        for row in rows {
            for (left, right) in zip(row, row.dropFirst()) {
                XCTAssertLessThanOrEqual(left.maxX, right.minX + 0.5)
                // One place in each row is empty.
                XCTAssertLessThanOrEqual(right.minX - left.maxX, left.width + 12, "no more space is empty")
                XCTAssertEqual(left.minY, right.minY, accuracy: 1)
            }
            for button in row { XCTAssertGreaterThanOrEqual(min(button.width, button.height), 43.9) }
            XCTAssertEqual(row.last?.maxX ?? 0, rows[0][4].maxX, accuracy: 1)
            XCTAssertEqual(row[0].minX, rows[0][0].minX, accuracy: 1)
        }
        XCTAssertEqual(frame(up).midX, frame("Section Below").midX, accuracy: 1, "like the arrows of a keyboard")
        for arrow in others + [up] {
            XCTAssertEqual(frame(arrow).width, frame(up).width, accuracy: 0.5, "all of one size")
        }
        XCTAssertGreaterThan(rows[0][0].minY, squares.maxY)
        XCTAssertLessThanOrEqual(rows[0][0].maxY, rows[1][0].minY + 0.5)
        XCTAssertLessThanOrEqual(rows[1][3].maxX, driver.app.frame.maxX)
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
        XCTAssertGreaterThanOrEqual(driver.app.buttons["What Taps Do"].frame.height, 43.9)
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
