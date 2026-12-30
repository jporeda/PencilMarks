// Walks through the home screen's own controls in the running app.

import XCTest

@MainActor
final class HomeWalkthroughTests: XCTestCase {
    override func setUp() async throws { continueAfterFailure = false }

    func testRandomAsksOnlyForTheSizeAndOpensAPuzzle() {
        let driver = AppDriver.launch()
        driver.tap("Random")
        XCTAssertTrue(driver.app.steppers.firstMatch.waitForExistence(timeout: 10))
        XCTAssertEqual(driver.app.steppers.count, 2)
        XCTAssertFalse(driver.app.staticTexts["Level"].exists)
        XCTAssertFalse(driver.app.staticTexts["Theme"].exists)
        driver.tap("Make Puzzle")
        XCTAssertTrue(driver.app.buttons["More"].waitForExistence(timeout: 15))
    }

    /// Export offers the random puzzles and each series, and makes the files for the share sheet.
    func testExportOffersTheRandomPuzzlesAndEachSeries() {
        let driver = AppDriver.launch()
        driver.makeSeries("Manor", [("People", ["Ada", "Ben"])])
        driver.choose("Export CSV", from: "Import and Export")
        XCTAssertTrue(driver.app.buttons["Random Puzzles"].waitForExistence(timeout: 10))
        XCTAssertFalse(driver.app.buttons["Random Puzzles"].isEnabled, "there are none yet")
        driver.value(of: "Manor", is: "1 category, 0 puzzles")
        driver.tap("Manor")
        let sheet = driver.app.otherElements["ActivityListView"]
        XCTAssertTrue(sheet.waitForExistence(timeout: 10))
        driver.checkRunning("opening the share sheet")
    }

    func testTheHomeScreenSaysWhenTheAppWasBuilt() {
        let driver = AppDriver.launch(environment: ["UITESTING_BUILD_TIME": "1798397199"])
        let built = driver.button(startingWith: "Random")
        let words = driver.app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH 'Built Dec 27, 2026'")).firstMatch
        XCTAssertTrue(words.waitForExistence(timeout: 10))
        if built.exists { XCTAssertLessThanOrEqual(words.frame.maxY, built.frame.minY) }
    }
}
