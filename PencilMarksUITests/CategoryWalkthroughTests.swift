// Walks through a category's sheet in the running app: its name, its items,
// adding many at once, and the photo import.

import XCTest

@MainActor
final class CategoryWalkthroughTests: XCTestCase {
    override func setUp() async throws { continueAfterFailure = false }

    func testACategoryNeedsItsOwnNameAndItsItemsCanBeChanged() {
        let driver = AppDriver.launch()
        driver.makeSeries("Manor", [("People", ["Ada"])])
        driver.tap(driver.app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Manor'")), named: "Manor")
        driver.tap("Add Category")
        let bar = driver.app.navigationBars["Add Category"]
        XCTAssertFalse(bar.buttons["Done"].isEnabled, "an empty name can't be saved")
        XCTAssertFalse(driver.app.buttons["Add Item"].isEnabled)
        driver.typeAtCursor("people", in: "Category name")
        XCTAssertFalse(bar.buttons["Done"].isEnabled, "a name the series has can't be saved")
        XCTAssertTrue(bar.buttons["Cancel"].exists)
        driver.app.typeText(" two")
        XCTAssertTrue(bar.buttons["Done"].isEnabled)

        driver.tap("Add Item")
        driver.typeAtCursor("Cat", in: "Item name")
        driver.tap("Done")
        driver.tap(driver.app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Icon for Cat'")),
                   named: "the icon of Cat")
        XCTAssertFalse(driver.app.keyboards.firstMatch.exists, "the icons open without the keyboard")
        driver.tap("Purple")
        driver.type("puppy", into: "Search icons")
        driver.tap("Dog")
        driver.tapOverKeyboard("Return")
        XCTAssertTrue(driver.app.buttons["Icon for Cat: Dog, purple"].waitForExistence(timeout: 10))
        XCTAssertFalse(bar.buttons["Cancel"].exists, "a saved category has nothing to cancel")

        driver.tap("Cat")
        driver.tap("Delete Item")
        XCTAssertTrue(driver.app.buttons["Cat"].waitForNonExistence(timeout: 10))
        bar.buttons["Done"].tap()
        XCTAssertTrue(driver.app.buttons["Category: people two"].waitForExistence(timeout: 10))
        driver.tap("Category: people two")
        driver.tap("Delete Category")
        XCTAssertTrue(driver.app.buttons["Category: people two"].waitForNonExistence(timeout: 10),
                      "an empty category goes without asking")
    }

    func testASuggestedNameIsSelectedAndCancelLeavesNothing() {
        let driver = AppDriver.launch()
        driver.startSeries("Manor")
        driver.tap("Set Up People")
        let field = driver.fields("Category name").matching(NSPredicate(format: "hasKeyboardFocus == true")).firstMatch
        XCTAssertTrue(field.waitForExistence(timeout: 10), "the cursor is in the name")
        XCTAssertEqual(field.value as? String, "People")
        driver.tap("Cancel")
        XCTAssertTrue(driver.app.buttons["Set Up People"].waitForExistence(timeout: 10))
        XCTAssertFalse(driver.app.buttons["Category: People"].exists)

        driver.tap("Set Up People")
        XCTAssertTrue(field.waitForExistence(timeout: 10))
        driver.typeAtCursor("Guests", in: "Category name")
        XCTAssertEqual(field.value as? String, "Guests", "typing replaces the suggestion")
        driver.tap("Done")
        XCTAssertTrue(driver.app.buttons["Category: Guests"].waitForExistence(timeout: 10))
        driver.tap("Add Items to Guests")
        XCTAssertTrue(driver.app.staticTexts["Edit Category"].waitForExistence(timeout: 10))
        // On the end of the word: a tap in the empty part of the field puts the cursor before it.
        driver.fields("Category name").firstMatch.coordinate(withNormalizedOffset: CGVector(dx: 0.15, dy: 0.5)).tap()
        XCTAssertTrue(field.waitForExistence(timeout: 10), "the cursor is in the name")
        driver.app.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: 6))
        XCTAssertTrue(driver.app.buttons["Keep Guests"].waitForExistence(timeout: 10), "\(field.value ?? "")")
        XCTAssertFalse(driver.app.navigationBars["Edit Category"].buttons["Done"].isEnabled)
        driver.tap("Keep Guests")
        driver.tap("Done")
        XCTAssertTrue(driver.app.buttons["Category: Guests"].waitForExistence(timeout: 10))
    }

    func testTheAddingBoxTakesReturnsRepeatsAndAPastedList() {
        let driver = AppDriver.launch()
        driver.startSeries("Manor")
        driver.tap("Set Up People")
        driver.tap("Add Item")
        XCTAssertTrue(driver.app.staticTexts["Add to People"].waitForExistence(timeout: 10))
        let buttonsAt = driver.app.buttons["Add"].frame
        driver.typeAtCursor("Ada", in: "Item name")
        // Quick Returns add one name once.
        driver.app.typeText("\n\n\n")
        XCTAssertTrue(driver.app.staticTexts["1 added"].waitForExistence(timeout: 10))
        driver.typeAtCursor("Ben", in: "Item name")
        driver.tap("Add")
        XCTAssertTrue(driver.app.staticTexts["2 added"].waitForExistence(timeout: 10))
        driver.typeAtCursor("ada", in: "Item name")
        driver.tap("Done")
        XCTAssertTrue(driver.app.staticTexts["People already has Ada."].waitForExistence(timeout: 10), "it stays open")
        driver.app.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: 3))
        XCTAssertTrue(driver.app.staticTexts["People already has Ada."].waitForNonExistence(timeout: 10), "the name is gone")

        driver.paste("• Cy\n2) Dot\n\nBen\nEve", in: "Item name")
        XCTAssertTrue(driver.app.staticTexts["Added 3. Left out 1 already here."].waitForExistence(timeout: 10), driver.onScreen)
        XCTAssertEqual(driver.fields("Item name").firstMatch.value as? String ?? "", "", "the list leaves the field")
        driver.tap("Undo")
        XCTAssertTrue(driver.app.staticTexts["2 added"].waitForExistence(timeout: 10))
        driver.paste("Cy, Dot, Eve", in: "Item name")
        XCTAssertTrue(driver.app.staticTexts["Added 3."].waitForExistence(timeout: 10))
        XCTAssertEqual(driver.app.buttons["Add"].frame, buttonsAt, "nothing moves as names go in")
        driver.tap("Done")
        for name in ["Ada", "Ben", "Cy", "Dot", "Eve"] {
            XCTAssertEqual(driver.app.buttons.matching(identifier: name).count, 1, name)
        }
        driver.tap("Done")
        let row = driver.app.buttons["Category: People"]
        XCTAssertTrue(row.waitForExistence(timeout: 10))
        XCTAssertEqual(row.value as? String, "5 items. Ready. Ada, Ben, Cy, Dot, Eve")
        XCTAssertTrue(driver.app.staticTexts["1 of 3 categories ready"].exists)
        XCTAssertTrue(driver.app.buttons["Set Up Places"].exists)
    }

    func testACategoryCanTakeItsItemsFromAPhoto() {
        let driver = AppDriver.launch()
        driver.startSeries("Manor")
        driver.tap("Import or Take Photo")
        XCTAssertTrue(driver.app.navigationBars["Import Category"].waitForExistence(timeout: 10))
        driver.tap("Cancel")
        driver.tap("Set Up People")
        driver.tap("Import or Take Photo")
        XCTAssertTrue(driver.app.navigationBars["Import Items"].waitForExistence(timeout: 10))
        driver.checkSays("Pencil Marks reads a list of items from the page. You check them before they are added to People.")
        driver.tap("Cancel")
        driver.tap("Add Item")
        XCTAssertTrue(driver.app.staticTexts["Add to People"].waitForExistence(timeout: 10))
    }
}
