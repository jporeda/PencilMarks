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
            if index == 0 { driver.tap("Category 1") }
            driver.choose(category.0, from: "Category \(index + 1)")
            driver.tap(index == 0 ? "Choose First 4" : "Choose All")
            driver.tap(index == 2 ? "Done" : "Next")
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
        driver.tap("Category 1")
        driver.choose("People", from: "Category 1")
        driver.tap(driver.fields("New name"), named: "New name")
        driver.typeLines(["Zed"])
        driver.app.typeText("Yan")
        driver.tap("Next")
        driver.choose("New Category…", from: "Category 2")
        driver.type("Pets", into: "Category 2 name")
        driver.type("Rex", into: "Pets item 1")
        driver.tap("New Puzzle")
        driver.value(of: "Category 1", is: "People, 2 of 4 items, Zed, Yan")
        driver.value(of: "Category 2", is: "Pets, 1 of 4 items, Rex")
        driver.tap("Category 1")
        driver.choose("New Category…", from: "Category 1")
        driver.choose("People", from: "Category 1")
        driver.tap("Import or Take Photo")
        XCTAssertTrue(driver.app.navigationBars["Import Category"].waitForExistence(timeout: 6))
        driver.tap("Cancel")
        driver.tap("New Puzzle")
        driver.tap("Import or Take Photo of Clues")
        XCTAssertTrue(driver.app.navigationBars["Import Clues"].waitForExistence(timeout: 6))
        driver.tap("Cancel")
        driver.checkRunning("cancelling the import")
    }

    func testChangeSeriesAndSizeWithNamesChosen() {
        let driver = AppDriver.launch()
        driver.makeSeries("Manor", [people, places])
        driver.makeSeries("Farm", [("People", ["Hal", "Ida"])])
        driver.choose("Type In a Puzzle", from: "Add Puzzle")
        driver.choose("Manor", from: "Series")
        driver.tap("Categories: 3, Increment")
        for (index, category) in [people, places].enumerated() {
            driver.tap("Category \(index + 1)")
            driver.choose(category.0, from: "Category \(index + 1)")
            driver.tap(index == 0 ? "Choose First 4" : "Choose All")
            driver.tap("New Puzzle")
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
        driver.tap("Category 1")
        driver.choose("Kind 2", from: "Category 1")
        XCTAssertTrue(driver.app.buttons["a2"].waitForExistence(timeout: 4))
        XCTAssertFalse(driver.app.buttons["a1"].exists, "another category's names are not offered")
        driver.tap("New Puzzle")
        driver.checkRunning("choosing from the new series")
    }
}
