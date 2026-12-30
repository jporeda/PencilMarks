// Walks through the properties of a category's items in the running app:
// filled in while adding, for every item, and in one item's box.

import XCTest

@MainActor
final class PropertyWalkthroughTests: XCTestCase {
    override func setUp() async throws { continueAfterFailure = false }

    /// Next goes on with the keyboard up: to the next property, then to the next person.
    func testPropertiesAreFilledInWhileAdding() {
        let driver = AppDriver.launch()
        driver.startSeries("Manor")
        driver.tap("Add Category")
        driver.typeAtCursor("People", in: "Category name")
        driver.tap("Manage Category Properties")
        driver.tap("Add Eye color")
        driver.type("Hobby", into: "New property")
        driver.app.typeText("\n")
        driver.typeAtCursor("Age", in: "New property")
        driver.tap("Save")
        driver.tap("Add Item")
        for name in ["Ada", "Ben"] {
            driver.typeAtCursor(name, in: "Item name")
            driver.app.typeText("\n")
        }
        driver.typeAtCursor("Cy", in: "Item name")
        driver.tap("Fill In Properties")
        driver.checkSays("1 of 3. Next: Ben")
        XCTAssertFalse(driver.app.buttons["Brown"].exists, "no value is suggested")
        driver.type("Brown", into: "Eye color for Ada")
        driver.tap("Next: Hobby")
        driver.typeAtCursor("Chess", in: "Hobby for Ada")
        driver.app.typeText("\n")
        driver.typeAtCursor("30", in: "Age for Ada")
        driver.tap("Next: Ben")
        driver.checkSays("2 of 3. Next: Cy")
        XCTAssertFalse(driver.app.buttons["Chess"].exists, "nor one another item has")
        driver.waitForCursor(in: "Eye color for Ben")
        driver.app.typeText("\n")
        driver.typeAtCursor("Chess", in: "Hobby for Ben")
        driver.app.typeText("\n")
        driver.waitForCursor(in: "Age for Ben")
        driver.app.typeText("\n")
        driver.checkSays("3 of 3. This is the last.")
        driver.tap("Save")
        driver.typeAtCursor("Dot", in: "Item name")
        driver.tap("Done")
        driver.value(of: "Ada", is: "3 of 3 filled in")
        driver.value(of: "Ben", is: "1 of 3 filled in")
        driver.value(of: "Dot", is: "0 of 3 filled in")
    }

    /// People of four, with three properties: Ada has all of them, Ben a hobby.
    private func openPeople() throws -> AppDriver {
        var manor = PuzzleSeed.manor()
        manor.categories[0].items = ["Ada", "Ben", "Cy", "Dot"]
        manor.categories[0].properties = [.init(name: "Eye color", values: ["Ada": "Brown"]),
                                          .init(name: "Hobby", values: ["Ada": "Chess", "Ben": "Chess"]),
                                          .init(name: "Age", values: ["Ada": "30"])]
        for index in manor.categories.indices.dropFirst() { manor.categories[index].items.removeLast() }
        manor.clues = ["Cy goes with Lantern."]
        (manor.matches, manor.done, manor.partlyDone, manor.reading) = ([], [], [], nil)
        let json = String(decoding: try JSONEncoder().encode(manor), as: UTF8.self)
        let driver = AppDriver.launch(environment: ["UITESTING_PUZZLE": json])
        driver.tap(driver.app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Manor,'")), named: "Manor")
        driver.tap("Categories")
        driver.tap("Category: People")
        return driver
    }

    func testAPropertyIsFilledInForEveryItemArchivedAndCancelled() throws {
        let driver = try openPeople()
        driver.tap("Manage Category Properties")
        driver.value(of: "Hobby", is: "2 of 4 filled in")
        driver.tap("Hobby")
        driver.type("Golf", into: "Hobby for Cy")
        driver.tap("Cancel")
        driver.tap("Discard Changes")
        driver.value(of: "Hobby", is: "2 of 4 filled in")
        driver.tap("Hobby")
        driver.type("Golf", into: "Hobby for Cy")
        driver.tapOverKeyboard("Next: Dot")
        driver.typeAtCursor("Tea", in: "Hobby for Dot")
        driver.tap("Save")
        driver.value(of: "Hobby", is: "4 of 4 filled in")
        driver.tap("Hobby")
        driver.tap("Archive Property")
        driver.checkSays("Archived Hobby")
        XCTAssertTrue(driver.app.buttons["Bring back Hobby"].exists)
        driver.tap("Undo")
        driver.value(of: "Hobby", is: "4 of 4 filled in")
        driver.tap("Cancel")
        driver.tap("Discard Changes")
        driver.value(of: "Cy", is: "0 of 3 filled in")
        driver.tap("Manage Category Properties")
        driver.value(of: "Hobby", is: "2 of 4 filled in")
        driver.tap("Hobby")
        driver.type("Golf", into: "Hobby for Cy")
        driver.tap("Save")
        driver.tap("Save")
        driver.value(of: "Cy", is: "1 of 3 filled in")
    }

    /// The order is changed once for the category, and an item's box follows it.
    func testPropertiesArePutInAnotherOrder() throws {
        let driver = try openPeople(), app = driver.app
        driver.tap("Manage Category Properties")
        driver.tap("Change Order")
        XCTAssertTrue(app.buttons["Move Eye color up"].waitForExistence(timeout: 10))
        XCTAssertFalse(app.buttons["Move Eye color up"].isEnabled, "it is the first")
        driver.tap("Move Age up")
        driver.tap("Move Age up")
        XCTAssertFalse(app.buttons["Move Age up"].isEnabled)
        app.navigationBars.buttons.firstMatch.tap()
        driver.tap("Save")
        for name in ["Ada", "Ben"] {
            driver.tap(name)
            let age = driver.fields("Age for \(name)").firstMatch
            XCTAssertTrue(age.waitForExistence(timeout: 10))
            XCTAssertLessThan(age.frame.minY, driver.fields("Eye color for \(name)").firstMatch.frame.minY, name)
            driver.tap("Return")
        }
    }

    /// Two properties become one, with a choice where both are filled in, and Undo takes them apart.
    func testTwoPropertiesAreCombined() throws {
        let driver = try openPeople()
        driver.tap("Manage Category Properties")
        driver.tap("Combine Two Properties")
        let combine = driver.app.navigationBars.buttons["Combine"]
        XCTAssertTrue(combine.waitForExistence(timeout: 10))
        XCTAssertFalse(combine.isEnabled)
        for name in ["Eye color", "Hobby"] { driver.tap(driver.app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", name)), named: name) }
        XCTAssertFalse(combine.isEnabled, "Ada has both")
        driver.tap("Both: Brown, Chess")
        combine.tap()
        driver.checkSays("Combined Eye color and Hobby")
        driver.value(of: "Eye color", is: "2 of 4 filled in")
        XCTAssertTrue(driver.app.buttons["Bring back Hobby"].exists)
        driver.tap("Undo")
        driver.value(of: "Eye color", is: "1 of 4 filled in")
        driver.value(of: "Hobby", is: "2 of 4 filled in")
    }

    /// Return and the arrows save the item. So does the keyboard's own Return key, which closes only the keyboard.
    func testAnItemsBoxSavesWithEveryButton() throws {
        let driver = try openPeople(), app = driver.app
        driver.tap("Ada")
        let buttons = ["Return", "Previous Item", "Next Item"].map { app.buttons[$0].firstMatch }
        XCTAssertTrue(buttons[0].waitForExistence(timeout: 10))
        for (left, right) in zip(buttons, buttons.dropFirst()) {
            XCTAssertLessThan(left.frame.maxX, right.frame.minX)
            XCTAssertEqual(left.frame.midY, right.frame.midY, accuracy: 1)
        }
        XCTAssertFalse(buttons[1].isEnabled, "nothing is before the first")
        driver.tap("Return")

        driver.tap("Cy")
        let place = buttons[0].frame
        driver.type("Hazel", into: "Eye color for Cy")
        XCTAssertEqual(buttons[0].frame, place, "the box stays as it is")
        XCTAssertGreaterThan(place.minY, app.keyboards.firstMatch.frame.minY, "the keyboard covers the buttons")
        driver.acceptTyping()
        XCTAssertTrue(driver.fields("Eye color for Cy").firstMatch.exists, "the box stays")
        driver.type("41", into: "Age for Cy")
        driver.acceptTyping()
        driver.tap("Next Item")
        driver.type("27", into: "Age for Dot")
        driver.acceptTyping()
        driver.tap("Previous Item")
        XCTAssertEqual(driver.fields("Age for Cy").firstMatch.value as? String, "41")
        driver.acceptTyping()
        driver.tap("Return")
        driver.value(of: "Cy", is: "2 of 3 filled in")
        driver.value(of: "Dot", is: "1 of 3 filled in")
    }

    func testPropertySuggestionsCanBeRemovedAndBroughtBack() {
        let driver = AppDriver.launch()
        driver.startSeries("Manor")
        driver.tap("Add Category")
        driver.typeAtCursor("People", in: "Category name")
        driver.tap("Manage Category Properties")
        driver.tap("Remove suggestion Height")
        let height = driver.app.buttons["Add Height"]
        XCTAssertTrue(height.waitForNonExistence(timeout: 10))
        driver.tap("Undo")
        XCTAssertTrue(height.waitForExistence(timeout: 10))
        driver.tap("Remove suggestion Height")
        driver.tap("Save")
        driver.tap("Manage Category Properties")
        XCTAssertTrue(driver.app.buttons["Add Weight"].waitForExistence(timeout: 10))
        XCTAssertFalse(height.exists, "it stays away")
        driver.tap("Remove All Suggestions")
        XCTAssertTrue(driver.app.buttons["Add Weight"].waitForNonExistence(timeout: 10))
        driver.tap("Bring Back Removed Suggestions")
        XCTAssertTrue(height.waitForExistence(timeout: 10))
    }
}
