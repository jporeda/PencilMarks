// Walks through setting up a puzzle in a series in the running app.

import XCTest

@MainActor
final class SetupWalkthroughTests: XCTestCase {
    private let people = ("People", ["Ada", "Ben", "Cy", "Dot", "Eve"])
    private let places = ("Places", ["Attic", "Barn", "Cellar", "Den"])
    private let things = ("Things", ["Map", "Coin", "Key", "Lamp"])

    override func setUp() async throws { continueAfterFailure = false }

    func testSetUpAndSaveAPuzzleFromASeries() {
        let driver = AppDriver.launch()
        driver.makeSeries("Manor", [people, places, things])
        driver.choose("Type In a Puzzle", from: "Add Puzzle")
        driver.choose("Manor", from: "Series")
        driver.type("Trophy", into: "Puzzle name")
        for (index, category) in [people, places, things].enumerated() {
            driver.choose(category.0, from: "Category \(index + 1)")
            driver.tap("Choose names from \(category.0)")
            driver.tap(index == 0 ? "Choose First 4" : "Choose All")
            driver.tap("Done")
        }
        driver.tap("Save")
        XCTAssertTrue(driver.app.buttons["More"].waitForExistence(timeout: 6))
        driver.goBack()
        driver.goBack()
        driver.choose("Type In a Puzzle", from: "Add Puzzle")
        driver.checkRunning("opening a second puzzle in the remembered series")
    }

    func testAddNewNamesAndANewCategoryInThePuzzle() {
        let driver = AppDriver.launch()
        driver.makeSeries("Manor", [people])
        driver.choose("Type In a Puzzle", from: "Add Puzzle")
        driver.choose("Manor", from: "Series")
        driver.choose("People", from: "Category 1")
        driver.tap("Choose names from People")
        driver.tap(driver.fields("New name"), named: "New name")
        driver.typeLines(["Zed"])
        driver.app.typeText("Yan")
        driver.tap("Done")
        driver.choose("New Category…", from: "Category 2")
        driver.type("Pets", into: "Category 2 name")
        driver.type("Rex", into: "Pets item 1")
        driver.choose("New Category…", from: "Category 1")
        driver.choose("People", from: "Category 1")
        driver.tap("Choose names from People")
        driver.tap("Cancel")
        driver.checkRunning("cancelling Choose Names")
    }

    func testChangeSeriesAndSizeWithNamesChosen() {
        let driver = AppDriver.launch()
        driver.makeSeries("Manor", [people, places])
        driver.makeSeries("Farm", [("People", ["Hal", "Ida"])])
        driver.choose("Type In a Puzzle", from: "Add Puzzle")
        driver.choose("Manor", from: "Series")
        driver.tap("Categories: 3, Increment")
        for (index, category) in [people, places].enumerated() {
            driver.choose(category.0, from: "Category \(index + 1)")
            driver.tap("Choose names from \(category.0)")
            driver.tap(index == 0 ? "Choose First 4" : "Choose All")
            driver.tap("Done")
        }
        for name in ["Farm", "None", "Manor", "New Series…", "Farm"] {
            driver.choose(name, from: "Series")
        }
        driver.tap("Items in each: 4, Decrement")
        driver.tap("Categories: 4, Decrement")
        driver.tap("Cancel")
        driver.checkRunning("cancelling the form")
    }

    func testMakeASeriesInTheFormAndUseItAgain() {
        let driver = AppDriver.launch()
        driver.choose("Type In a Puzzle", from: "Add Puzzle")
        driver.choose("New Series…", from: "Series")
        driver.tap(driver.fields("Series name"), named: "Series name")
        driver.typeLines(["Manor", "Trophy"])
        for number in 1...3 {
            driver.typeLines(["Kind \(number)"] + ["a", "b", "c", "d"].map { "\($0)\(number)" })
        }
        driver.tap("Save")
        XCTAssertTrue(driver.app.buttons["More"].waitForExistence(timeout: 6))
        driver.goBack()
        driver.goBack()
        driver.choose("Type In a Puzzle", from: "Add Puzzle")
        driver.choose("Kind 2", from: "Category 1")
        driver.tap("Choose names from Kind 2")
        XCTAssertTrue(driver.app.buttons["a2"].waitForExistence(timeout: 4))
        XCTAssertFalse(driver.app.buttons["a1"].exists, "another category's names are not offered")
        driver.tap("Cancel")
        driver.checkRunning("choosing from the new series")
    }
}
