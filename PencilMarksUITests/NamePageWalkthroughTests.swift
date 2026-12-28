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
            driver.openNamePage("Dot")
            driver.checkSays("2 clues mention Dot")
            XCTAssertFalse(driver.button(startingWith: "Show All").exists)
            // All Clues, which has it, is under this page.
            XCTAssertFalse(driver.app.buttons["Clue 1: Cy goes with Lantern."].firstMatch.isHittable)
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
            driver.tap("Find a Name")
            driver.tap("Ada")
            driver.value(of: "Age", is: "34")
            driver.value(of: "Eye color", is: "Not filled in")
        }
    }

    func testANameWithoutPropertiesSaysWhy() throws {
        let loose = try AppDriver.open(.garden())
        loose.openNamePage("Ada")
        loose.checkSays("This puzzle is not in a series")
        loose.checkSays("1 clue mentions Ada")

        let driver = try AppDriver.open(.manor())
        driver.openNamePage("Ada")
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

    /// A name beside the grid opens its category with that name on top. The arrows beside Return go round the others.
    func testANameOpensItsCategoryWithItOnTop() throws {
        let driver = try AppDriver.open(.manorWithProperties()), app = driver.app
        let people = ["Ada", "Ben", "Cy", "Dot", "Alexandra Montgomery"], tapped = ["Cy", "Ada", "Ben", "Dot", "Alexandra Montgomery"]
        driver.tap("Cy")
        driver.checkSays("1 of 4")
        driver.checkSays("34")
        XCTAssertEqual(driver.cards(people), tapped)
        let names = ["Previous Category", "Return", "Next Category"], places = names.map { app.buttons[$0].frame }
        for (left, right) in zip(places, places.dropFirst()) {
            XCTAssertEqual(left.midY, right.midY, accuracy: 1, "in one row")
            XCTAssertLessThan(left.maxX, right.minX)
        }
        XCTAssertGreaterThan(places[1].minY, app.frame.height * 0.8)
        driver.tap("Next Category")
        driver.checkSays("2 of 4")
        let rooms = ["Library", "Kitchen", "Attic", "Cellar", "Hall"]
        XCTAssertEqual(driver.cards(rooms), rooms, "in their usual order")
        // Rooms has no values, so its five items share the whole page.
        let pencils = rooms.map { app.buttons["Edit \($0)"].frame }
        XCTAssertGreaterThan(pencils[4].minY - pencils[0].minY, app.frame.height * 0.5)
        XCTAssertLessThan(pencils[4].maxY, places[0].minY)
        driver.tap("Previous Category")
        XCTAssertEqual(driver.cards(people), tapped, "the tapped one is still on top")
        driver.tap("Previous Category")
        driver.checkSays("4 of 4")
        XCTAssertEqual(names.map { app.buttons[$0].frame }, places, "no button moves")
        driver.tap("Return")
        driver.tap("Whole Grid")
        driver.showLabels("Names")
        driver.tap("Lantern")
        driver.checkSays("3 of 4")
        XCTAssertEqual(driver.cards(["Map", "Key", "Lantern", "Teapot", "Bell"]), ["Lantern", "Map", "Key", "Teapot", "Bell"])
        driver.tap("Return")
        XCTAssertTrue(driver.square("Ada, Library").isHittable)
    }

    /// Only the pencil opens an item, and what is saved shows there and on the grid.
    func testAnItemIsEditedWithItsPencil() throws {
        let driver = try AppDriver.open(.manorWithProperties())
        driver.tap("Ada")
        let pencil = driver.app.buttons["Edit Ada"], card = driver.card("Ada")
        XCTAssertTrue(pencil.waitForExistence(timeout: 10))
        XCTAssertGreaterThanOrEqual(min(pencil.frame.width, pencil.frame.height), 43.9)
        // On the name's line, also in a card that is higher than its words.
        // The words have 12 points of the card above and under them, and the pencil's target takes those too.
        XCTAssertEqual(pencil.frame.minY, card.frame.minY - 12, accuracy: 1)
        XCTAssertLessThanOrEqual(pencil.frame.maxY, card.frame.maxY + 13, "the card is no higher for it")
        card.tap()
        XCTAssertFalse(driver.app.buttons["Save"].waitForExistence(timeout: 1), "the card itself opens nothing")
        pencil.tap()
        driver.checkSays("Changes stay in this puzzle.")
        XCTAssertFalse(driver.app.buttons["Delete Item"].exists)
        driver.type("h", into: "Item name")
        driver.tap("Save")
        // The letter goes where the tap put the cursor, before the name or after it.
        let changed = driver.app.buttons.matching(NSPredicate(format: "label IN {'Edit hAda', 'Edit Adah'}")).firstMatch
        XCTAssertTrue(changed.waitForExistence(timeout: 10), driver.onScreen)
        let name = changed.label.replacingOccurrences(of: "Edit ", with: "")
        driver.tap("Return")
        XCTAssertTrue(driver.square("\(name), Library").exists)
    }
}
