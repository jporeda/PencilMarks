// Walks through making, changing and deleting series in the running app, and
// the puzzles made in them.

import XCTest

@MainActor
final class SeriesWalkthroughTests: XCTestCase {
    override func setUp() async throws { continueAfterFailure = false }

    func testMakeEditAndDeleteASeries() {
        let driver = AppDriver.launch()
        driver.tap("New Series")
        driver.type("Manor", into: "Series name")
        driver.tap("Save")
        driver.addCategory("People", ["Ada", "Ben"])
        driver.addCategory("Places", ["Attic", "Barn"])
        driver.tap("Category: People")
        driver.tap("Ada")
        driver.typeAtCursor("h", in: "Item name")
        driver.tap(driver.app.buttons.matching(NSPredicate(format: "label == 'Save'")), named: "Save in the popup")
        driver.app.buttons["Adah"].swipeLeft()
        driver.tap("Delete")
        XCTAssertTrue(driver.app.buttons["Adah"].waitForNonExistence(timeout: 10))
        XCTAssertTrue(driver.app.staticTexts["Deleted Adah"].exists)
        driver.tap("Undo")
        XCTAssertTrue(driver.app.buttons["Adah"].waitForExistence(timeout: 10), "Undo puts it back")
        driver.tap("Done")
        driver.app.buttons["Category: Places"].swipeLeft()
        driver.tap("Delete")
        driver.tap(driver.app.alerts.buttons.matching(identifier: "Delete"), named: "Delete in the alert")
        XCTAssertTrue(driver.app.buttons["Category: Places"].waitForNonExistence(timeout: 10))
        driver.choose("Rename Series", from: "Series Options")
        driver.type(" House", into: "Series name")
        driver.tap("Save")
        XCTAssertTrue(driver.app.staticTexts["Manor House"].waitForExistence(timeout: 10))
        driver.choose("Delete Series", from: "Series Options")
        driver.tap(driver.app.alerts.buttons.matching(identifier: "Delete Forever"), named: "Delete Forever")
        XCTAssertTrue(driver.app.staticTexts["No Series Yet"].waitForExistence(timeout: 10))
        driver.checkRunning("deleting the only series")
    }

    func testDeleteFromTheListAndCancelNaming() {
        let driver = AppDriver.launch()
        driver.makeSeries("Manor", [("People", ["Ada"])])
        driver.makeSeries("Farm", [("People", ["Cy"])])
        driver.tap("New Series")
        driver.tap("Cancel")
        let row = driver.app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Farm'")).firstMatch
        XCTAssertTrue(row.waitForExistence(timeout: 10))
        row.swipeLeft()
        driver.tap("Delete")
        driver.tap(driver.app.alerts.buttons.matching(identifier: "Delete Forever"), named: "Delete Forever")
        XCTAssertTrue(row.waitForNonExistence(timeout: 10), "Farm is gone")
        XCTAssertTrue(driver.button(startingWith: "Manor").exists, "Manor stays")
    }

    func testAPuzzleMovesBetweenSeries() {
        let driver = AppDriver.launch()
        driver.makeSeries("Manor", [("People", ["Ada"])])
        driver.choose("Try the Sample Puzzle", from: "Add Puzzle")
        driver.choose("Add to a Series", from: "More")
        driver.tap("Manor")
        driver.type("Farm", into: "Series name")
        driver.tap("Move to New Series")
        driver.tap("Remove from Series")
        driver.tap("Done")
        driver.choose("Edit Names", from: "More")
        driver.tap("Cancel")
        driver.goBack()
        for series in ["Manor", "Farm"] { XCTAssertTrue(driver.button(startingWith: series).waitForExistence(timeout: 10), series) }
        let ofNoSeries = driver.app.buttons.matching(NSPredicate(format: "label CONTAINS 'items each'"))
        XCTAssertEqual(ofNoSeries.count, 1, "the puzzle is of no series again")
    }

    func testMakeAndPlayAPuzzleInASeries() {
        let driver = AppDriver.launch()
        driver.makeSeries("Manor", [("People", ["Ada", "Ben", "Cy"]), ("Rooms", ["Attic", "Barn", "Den"])])
        driver.tap(driver.app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Manor'")), named: "Manor")
        driver.tap("New Puzzle")
        XCTAssertTrue(driver.app.buttons["Make One for Me"].waitForExistence(timeout: 10))
        XCTAssertFalse(driver.app.buttons["Make One for Me"].isEnabled, "two categories are not enough")
        driver.tap("Cancel")
        driver.addCategory("Things", ["Map", "Coin", "Key"])
        XCTAssertTrue(driver.app.staticTexts["3 of 3 categories ready"].waitForNonExistence(timeout: 10))
        XCTAssertFalse(driver.button(startingWith: "Set Up").exists, "the guide goes once 3 are ready")

        driver.tap("New Puzzle")
        driver.tap("Make One for Me")
        driver.tap("Items of People")
        driver.tap("Next")
        driver.tap("Next")
        driver.tap("Coin")
        driver.tap("Done")
        driver.tap("Make Puzzle")
        XCTAssertTrue(driver.app.buttons["More"].waitForExistence(timeout: 15))
        driver.goBack()
        let made = driver.app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Manor 1'")).firstMatch
        XCTAssertTrue(made.waitForExistence(timeout: 10), "the puzzle is listed in its series")
        XCTAssertFalse(driver.app.buttons["Category: People"].exists, "with a puzzle, categories fold to a row")
        driver.tap("Categories")
        driver.tap("Category: Rooms")
        driver.tap("Done")
        driver.app.buttons["Category: Rooms"].swipeLeft()
        driver.tap("Delete")
        driver.tap(driver.app.alerts.buttons.matching(identifier: "Cancel"), named: "Cancel in the alert")
        XCTAssertTrue(driver.app.buttons["Category: Rooms"].exists)
        driver.goBack()
        made.tap()
        XCTAssertTrue(driver.app.buttons["More"].waitForExistence(timeout: 10))
        driver.goBack()
        driver.goBack()
        let row = driver.app.buttons.matching(NSPredicate(format: "label CONTAINS '1 in progress'"))
        XCTAssertTrue(row.firstMatch.waitForExistence(timeout: 10))
        XCTAssertFalse(made.exists, "a series' puzzle is not in the home screen's own list")
    }

    func testTypingInFromASeriesStartsInIt() {
        let driver = AppDriver.launch()
        driver.makeSeries("Farm", [("Pets", ["Rex"])])
        driver.makeSeries("Manor", [("People", ["Ada"])])
        driver.tap(driver.app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Farm'")), named: "Farm")
        driver.tap("New Puzzle")
        driver.tap("Type In My Own")
        let series = driver.app.buttons.matching(NSPredicate(format: "label == 'Series' AND value == 'Farm'"))
        XCTAssertTrue(series.firstMatch.waitForExistence(timeout: 10), "the form is set to this series")
        driver.tap("Cancel")
        driver.tap("New Puzzle")
        driver.tap("Scan or Import a Page")
        XCTAssertTrue(driver.app.navigationBars["Import Puzzle"].waitForExistence(timeout: 10))
        driver.tap("Cancel")
        driver.checkRunning("leaving the importer")
    }
}
