// Walks through the series screens in the running app.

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
        XCTAssertTrue(driver.app.buttons["Adah"].waitForNonExistence(timeout: 4))
        XCTAssertTrue(driver.app.staticTexts["Deleted Adah"].exists)
        driver.tap("Undo")
        XCTAssertTrue(driver.app.buttons["Adah"].waitForExistence(timeout: 4), "Undo puts it back")
        driver.tap("Done")
        driver.app.buttons["Category: Places"].swipeLeft()
        driver.tap("Delete")
        driver.tap(driver.app.alerts.buttons.matching(identifier: "Delete"), named: "Delete in the alert")
        XCTAssertTrue(driver.app.buttons["Category: Places"].waitForNonExistence(timeout: 4))
        driver.choose("Rename Series", from: "Series Options")
        driver.type(" House", into: "Series name")
        driver.tap("Save")
        XCTAssertTrue(driver.app.staticTexts["Manor House"].waitForExistence(timeout: 4))
        driver.choose("Delete Series", from: "Series Options")
        driver.tap(driver.app.alerts.buttons.matching(identifier: "Delete Forever"), named: "Delete Forever")
        XCTAssertTrue(driver.app.staticTexts["No Series Yet"].waitForExistence(timeout: 4))
        driver.checkRunning("deleting the only series")
    }

    func testDeleteFromTheListAndCancelNaming() {
        let driver = AppDriver.launch()
        driver.makeSeries("Manor", [("People", ["Ada"])])
        driver.makeSeries("Farm", [("People", ["Cy"])])
        driver.tap("New Series")
        driver.tap("Cancel")
        let row = driver.app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Farm'")).firstMatch
        XCTAssertTrue(row.waitForExistence(timeout: 4))
        row.swipeLeft()
        driver.tap("Delete")
        driver.tap(driver.app.alerts.buttons.matching(identifier: "Delete Forever"), named: "Delete Forever")
        sleep(1)
        driver.checkRunning("deleting a series from the list")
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
        driver.checkRunning("returning to the home screen")
    }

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
        driver.tap("Save")
        XCTAssertTrue(driver.app.buttons["Icon for Cat: Dog, purple"].waitForExistence(timeout: 4))
        XCTAssertFalse(bar.buttons["Cancel"].exists, "a saved category has nothing to cancel")

        driver.tap("Cat")
        driver.tap("Delete Item")
        XCTAssertTrue(driver.app.buttons["Cat"].waitForNonExistence(timeout: 4))
        bar.buttons["Done"].tap()
        XCTAssertTrue(driver.app.buttons["Category: people two"].waitForExistence(timeout: 4))
        driver.tap("Category: people two")
        driver.tap("Delete Category")
        XCTAssertTrue(driver.app.buttons["Category: people two"].waitForNonExistence(timeout: 4),
                      "an empty category goes without asking")
    }

    func testASuggestedNameIsSelectedAndCancelLeavesNothing() {
        let driver = AppDriver.launch()
        driver.startSeries("Manor")
        driver.tap("Set Up People")
        let field = driver.fields("Category name").matching(NSPredicate(format: "hasKeyboardFocus == true")).firstMatch
        XCTAssertTrue(field.waitForExistence(timeout: 4), "the cursor is in the name")
        XCTAssertEqual(field.value as? String, "People")
        driver.tap("Cancel")
        XCTAssertTrue(driver.app.buttons["Set Up People"].waitForExistence(timeout: 4))
        XCTAssertFalse(driver.app.buttons["Category: People"].exists)

        driver.tap("Set Up People")
        XCTAssertTrue(field.waitForExistence(timeout: 4))
        driver.typeAtCursor("Guests", in: "Category name")
        XCTAssertEqual(field.value as? String, "Guests", "typing replaces the suggestion")
        driver.tap("Done")
        XCTAssertTrue(driver.app.buttons["Category: Guests"].waitForExistence(timeout: 4))
        driver.tap("Add Items to Guests")
        XCTAssertTrue(driver.app.staticTexts["Edit Category"].waitForExistence(timeout: 4))
        // On the end of the word: a tap in the empty part of the field puts the cursor before it.
        driver.fields("Category name").firstMatch.coordinate(withNormalizedOffset: CGVector(dx: 0.15, dy: 0.5)).tap()
        XCTAssertTrue(field.waitForExistence(timeout: 4), "the cursor is in the name")
        driver.app.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: 6))
        XCTAssertTrue(driver.app.buttons["Keep Guests"].waitForExistence(timeout: 4), "\(field.value ?? "")")
        XCTAssertFalse(driver.app.navigationBars["Edit Category"].buttons["Done"].isEnabled)
        driver.tap("Keep Guests")
        driver.tap("Done")
        XCTAssertTrue(driver.app.buttons["Category: Guests"].waitForExistence(timeout: 4))
    }

    func testTheAddingBoxTakesReturnsRepeatsAndAPastedList() {
        let driver = AppDriver.launch()
        driver.startSeries("Manor")
        driver.tap("Set Up People")
        driver.tap("Add Item")
        XCTAssertTrue(driver.app.staticTexts["Add to People"].waitForExistence(timeout: 4))
        let buttonsAt = driver.app.buttons["Add"].frame
        driver.typeAtCursor("Ada", in: "Item name")
        // Quick Returns add one name once.
        driver.app.typeText("\n\n\n")
        driver.typeAtCursor("Ben", in: "Item name")
        driver.tap("Add")
        XCTAssertTrue(driver.app.staticTexts["2 added"].waitForExistence(timeout: 4))
        driver.typeAtCursor("ada", in: "Item name")
        driver.tap("Done")
        XCTAssertTrue(driver.app.staticTexts["People already has Ada."].waitForExistence(timeout: 4), "it stays open")
        driver.app.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: 3))
        XCTAssertTrue(driver.app.staticTexts["People already has Ada."].waitForNonExistence(timeout: 4), "the name is gone")

        driver.paste("• Cy\n2) Dot\n\nBen\nEve", in: "Item name")
        XCTAssertTrue(driver.app.staticTexts["Added 3. Left out 1 already here."].waitForExistence(timeout: 4), driver.onScreen)
        XCTAssertEqual(driver.fields("Item name").firstMatch.value as? String ?? "", "", "the list leaves the field")
        driver.tap("Undo")
        XCTAssertTrue(driver.app.staticTexts["2 added"].waitForExistence(timeout: 4))
        driver.paste("Cy, Dot, Eve", in: "Item name")
        XCTAssertTrue(driver.app.staticTexts["Added 3."].waitForExistence(timeout: 4))
        XCTAssertEqual(driver.app.buttons["Add"].frame, buttonsAt, "nothing moves as names go in")
        driver.tap("Done")
        for name in ["Ada", "Ben", "Cy", "Dot", "Eve"] {
            XCTAssertEqual(driver.app.buttons.matching(identifier: name).count, 1, name)
        }
        driver.tap("Done")
        let row = driver.app.buttons["Category: People"]
        XCTAssertTrue(row.waitForExistence(timeout: 4))
        XCTAssertEqual(row.value as? String, "5 items. Ready. Ada, Ben, Cy, Dot, Eve")
        XCTAssertTrue(driver.app.staticTexts["1 of 3 categories ready"].exists)
        XCTAssertTrue(driver.app.buttons["Set Up Places"].exists)
    }

    func testTheBarShowsTheNameOnceItHasScrolledAwayAndSaveNeedsAName() {
        let driver = AppDriver.launch(largestText: true)
        driver.tap("New Series")
        let save = driver.app.navigationBars["New Series"].buttons["Save"]
        XCTAssertTrue(save.waitForExistence(timeout: 4))
        XCTAssertFalse(save.isEnabled, "an empty name can't be saved")
        driver.typeAtCursor("Alexandra Montgomery", in: "Series name")
        XCTAssertTrue(save.isEnabled)
        save.tap()
        let bar = driver.app.navigationBars["Series"]
        XCTAssertTrue(bar.staticTexts["Series"].waitForExistence(timeout: 4))
        driver.app.swipeUp()
        XCTAssertTrue(bar.staticTexts["Alexandra Montgomery"].waitForExistence(timeout: 4))
        for _ in 0..<3 { driver.app.swipeDown() }
        XCTAssertTrue(bar.staticTexts["Series"].waitForExistence(timeout: 4))
    }

    func testRandomAsksOnlyForTheSizeAndOpensAPuzzle() {
        let driver = AppDriver.launch()
        driver.tap("Random")
        XCTAssertTrue(driver.app.steppers.firstMatch.waitForExistence(timeout: 4))
        XCTAssertEqual(driver.app.steppers.count, 2)
        XCTAssertFalse(driver.app.staticTexts["Level"].exists)
        XCTAssertFalse(driver.app.staticTexts["Theme"].exists)
        driver.tap("Make Puzzle")
        XCTAssertTrue(driver.app.buttons["More"].waitForExistence(timeout: 15))
    }

    func testTheBoxesKeepTheirButtonsInViewAtTheLargestTextSize() {
        let driver = AppDriver.launch(largestText: true)
        driver.startSeries("Manor")
        driver.tap("Add Category")
        driver.typeAtCursor("People", in: "Category name")
        driver.tap("Add Item")
        driver.typeAtCursor("Alexandra Montgomery", in: "Item name")
        let field = driver.fields("Item name").firstMatch
        let (add, done) = (driver.app.buttons["Add"], driver.app.buttons["Done"].firstMatch)
        func checkInView(_ when: String) {
            let keyboard = driver.app.keyboards.firstMatch.frame
            XCTAssertGreaterThan(field.frame.width, driver.app.frame.width * 0.8, when)
            for button in [add, done] {
                XCTAssertTrue(button.isHittable, when)
                XCTAssertGreaterThanOrEqual(button.frame.minY, field.frame.maxY, when)
                XCTAssertLessThanOrEqual(button.frame.maxY, keyboard.minY, when)
            }
        }
        checkInView("with a name on two lines")
        add.tap()
        driver.typeAtCursor("Wwwwwwwwwwwwwwwwwwww", in: "Item name")
        checkInView("with twenty wide letters")
        add.tap()
        driver.typeAtCursor("alexandra montgomery", in: "Item name")
        add.tap()
        XCTAssertTrue(driver.app.staticTexts["People already has Alexandra Montgomery."].waitForExistence(timeout: 4))
        checkInView("with a repeat's message")
        driver.app.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: 20))
        done.tap()
        driver.tap("Alexandra Montgomery")
        XCTAssertTrue(driver.app.buttons["Save"].waitForExistence(timeout: 4))
        XCTAssertTrue(driver.app.buttons["Save"].isHittable && driver.app.buttons["Cancel"].isHittable)
        driver.tap("Cancel")
        driver.tap("Done")
        driver.checkRunning("adding items at the largest text size")
    }

    /// Properties while adding people, later for one property, and in one item's box.
    func testPropertiesAreFilledInWhileAddingAndLater() {
        let driver = AppDriver.launch()
        driver.startSeries("Manor")
        driver.tap("Add Category")
        driver.typeAtCursor("People", in: "Category name")
        driver.tap("Properties")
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
        // Next goes on with the keyboard up: to the next property, then to the next person.
        driver.tap("Next: Hobby")
        driver.typeAtCursor("Chess", in: "Hobby for Ada")
        driver.app.typeText("\n")
        driver.typeAtCursor("30", in: "Age for Ada")
        driver.tap("Next: Ben")
        driver.checkSays("2 of 3. Next: Cy")
        XCTAssertFalse(driver.app.buttons["Chess"].exists, "nor one another item has")
        driver.typeLines(["", "Chess", ""])
        driver.checkSays("3 of 3. This is the last.")
        driver.tap("Save")
        driver.typeAtCursor("Dot", in: "Item name")
        driver.tap("Done")

        driver.value(of: "Ada", is: "3 of 3 filled in")
        driver.tap("Properties")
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
        driver.tap("Properties")
        driver.value(of: "Hobby", is: "2 of 4 filled in")
        driver.tap("Hobby")
        driver.type("Golf", into: "Hobby for Cy")
        driver.tap("Save")
        driver.tap("Save")

        fillInFromTheItemsBox(driver)
    }

    private func fillInFromTheItemsBox(_ driver: AppDriver) {
        driver.tap("Cy")
        driver.type("Hazel", into: "Eye color for Cy")
        driver.tap("Cancel")
        driver.value(of: "Cy", is: "1 of 3 filled in")
        driver.tap("Cy")
        driver.type("Hazel", into: "Eye color for Cy")
        driver.tap("Save")
        driver.value(of: "Cy", is: "2 of 3 filled in")

        // Next after the last property saves the item and opens the one after it.
        driver.tap("Cy")
        driver.tap(driver.fields("Age for Cy"), named: "Age for Cy")
        driver.app.typeText("41")
        driver.tap("Next: Dot")
        driver.typeAtCursor("Green", in: "Eye color for Dot")
        driver.tap("Save")
        driver.value(of: "Cy", is: "3 of 3 filled in")
        driver.value(of: "Dot", is: "1 of 3 filled in")
    }

    func testPropertySuggestionsCanBeRemovedAndBroughtBack() {
        let driver = AppDriver.launch()
        driver.startSeries("Manor")
        driver.tap("Add Category")
        driver.typeAtCursor("People", in: "Category name")
        driver.tap("Properties")
        driver.tap("Remove suggestion Height")
        let height = driver.app.buttons["Add Height"]
        XCTAssertTrue(height.waitForNonExistence(timeout: 4))
        driver.tap("Undo")
        XCTAssertTrue(height.waitForExistence(timeout: 4))
        driver.tap("Remove suggestion Height")
        driver.tap("Save")
        driver.tap("Properties")
        XCTAssertTrue(driver.app.buttons["Add Weight"].waitForExistence(timeout: 4))
        XCTAssertFalse(height.exists, "it stays away")
        driver.tap("Remove All Suggestions")
        XCTAssertTrue(driver.app.buttons["Add Weight"].waitForNonExistence(timeout: 4))
        driver.tap("Bring Back Removed Suggestions")
        XCTAssertTrue(height.waitForExistence(timeout: 4))
    }

    func testACategoryCanTakeItsItemsFromAPhoto() {
        let driver = AppDriver.launch()
        driver.startSeries("Manor")
        driver.tap("Import or Take Photo")
        XCTAssertTrue(driver.app.navigationBars["Import Category"].waitForExistence(timeout: 6))
        driver.tap("Cancel")
        driver.tap("Set Up People")
        driver.tap("Import or Take Photo")
        XCTAssertTrue(driver.app.navigationBars["Import Items"].waitForExistence(timeout: 6))
        driver.checkSays("Pencil Marks reads a list of items from the page. You check them before they are added to People.")
        driver.tap("Cancel")
        driver.tap("Add Item")
        XCTAssertTrue(driver.app.staticTexts["Add to People"].waitForExistence(timeout: 4))
    }

    /// Export offers the random puzzles and each series, and makes the files for the share sheet.
    func testExportOffersTheRandomPuzzlesAndEachSeries() {
        let driver = AppDriver.launch()
        driver.makeSeries("Manor", [("People", ["Ada", "Ben"])])
        driver.choose("Export CSV", from: "Import and Export")
        XCTAssertTrue(driver.app.buttons["Random Puzzles"].waitForExistence(timeout: 4))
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
        XCTAssertTrue(words.waitForExistence(timeout: 4))
        if built.exists { XCTAssertLessThanOrEqual(words.frame.maxY, built.frame.minY) }
    }

    func testEverythingIsThereAfterTheAppIsLeftHalfway() {
        let driver = AppDriver.launch()
        driver.startSeries("Manor")
        driver.tap("Set Up People")
        driver.tap("Add Item")
        driver.typeAtCursor("Ada", in: "Item name")
        driver.app.typeText("\n")
        driver.typeAtCursor("Be", in: "Item name")
        XCUIDevice.shared.press(.home)
        driver.app.activate()
        XCTAssertTrue(driver.app.staticTexts["1 added"].waitForExistence(timeout: 4))
        XCTAssertEqual(driver.fields("Item name").firstMatch.value as? String, "Be")
        driver.tap("Done")
        XCTAssertTrue(driver.app.buttons["Be"].waitForExistence(timeout: 4))
    }

    func testMakeAndPlayAPuzzleInASeries() {
        let driver = AppDriver.launch()
        driver.makeSeries("Manor", [("People", ["Ada", "Ben", "Cy"]), ("Rooms", ["Attic", "Barn", "Den"])])
        driver.tap(driver.app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Manor'")), named: "Manor")
        driver.tap("New Puzzle")
        XCTAssertTrue(driver.app.buttons["Make One for Me"].waitForExistence(timeout: 4))
        XCTAssertFalse(driver.app.buttons["Make One for Me"].isEnabled, "two categories are not enough")
        driver.tap("Cancel")
        driver.addCategory("Things", ["Map", "Coin", "Key"])
        XCTAssertTrue(driver.app.staticTexts["3 of 3 categories ready"].waitForNonExistence(timeout: 4))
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
        XCTAssertTrue(made.waitForExistence(timeout: 4), "the puzzle is listed in its series")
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
        XCTAssertTrue(driver.app.buttons["More"].waitForExistence(timeout: 6))
        driver.goBack()
        driver.goBack()
        let row = driver.app.buttons.matching(NSPredicate(format: "label CONTAINS '1 in progress'"))
        XCTAssertTrue(row.firstMatch.waitForExistence(timeout: 4))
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
        XCTAssertTrue(series.firstMatch.waitForExistence(timeout: 4), "the form is set to this series")
        driver.tap("Cancel")
        driver.tap("New Puzzle")
        driver.tap("Scan or Import a Page")
        XCTAssertTrue(driver.app.navigationBars["Import Puzzle"].waitForExistence(timeout: 4))
        driver.tap("Cancel")
        driver.checkRunning("leaving the importer")
    }
}
