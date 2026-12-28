// Walks through what a puzzle says about its names in the running app: a
// name's page, the Category page, and changing an item for one puzzle.

import XCTest

@MainActor
final class NamePageWalkthroughTests: XCTestCase {
    override func setUp() async throws { continueAfterFailure = false }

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
        XCTAssertTrue(driver.app.buttons["Find a Name"].waitForExistence(timeout: 10))
        XCTAssertTrue(driver.app.buttons["Return"].isHittable)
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
        XCTAssertTrue(changed.waitForExistence(timeout: 10), driver.onScreen)
        let name = changed.label.replacingOccurrences(of: ", Age, 34", with: "")
        driver.tap("Return")
        XCTAssertTrue(driver.square("\(name), Library").exists)
    }
}
