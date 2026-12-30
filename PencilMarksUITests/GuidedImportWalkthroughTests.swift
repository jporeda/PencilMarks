// Walks through the guided photo import in the running app. The tests have no
// camera: each Take Photo gets the next page of made-up words the test gave.

import XCTest

@MainActor
final class GuidedImportWalkthroughTests: XCTestCase {
    override func setUp() async throws { continueAfterFailure = false }

    private static let pagesKey = "UITESTING_GUIDED_PAGES"
    private static let things = "Map\nCoin\nKey"
    private static let clues = "1. Ada was in the Attic today.\n2. Ben never had the Coin today."

    private func environment(pages: [String]) throws -> [String: String] {
        let json = String(decoding: try JSONEncoder().encode(pages), as: UTF8.self)
        return AppDriver.ownStore.merging([Self.pagesKey: json]) { $1 }
    }

    /// A series with two categories of three, opened on its New Puzzle screen.
    private func newPuzzleInManor(_ driver: AppDriver) {
        driver.makeSeries("Manor", [("People", ["Ada", "Ben", "Cy"]), ("Rooms", ["Attic", "Barn", "Den"])])
        openNewPuzzle(driver)
    }

    private func openNewPuzzle(_ driver: AppDriver) {
        driver.tap(driver.app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Manor'")), named: "Manor")
        driver.tap("New Puzzle")
    }

    private func part(_ driver: AppDriver, _ name: String) -> XCUIElement {
        driver.app.descendants(matching: .any).matching(identifier: "guided.\(name)").firstMatch
    }

    /// Waits for the main button to say this, then gives where the message and the three buttons are.
    private func dock(_ driver: AppDriver, main title: String, file: StaticString = #filePath, line: UInt = #line) -> [CGRect] {
        let main = driver.app.buttons.matching(NSPredicate(format: "identifier == 'guided.main' AND label == %@", title)).firstMatch
        XCTAssertTrue(main.waitForExistence(timeout: 10), "the main button doesn't say \(title). \(driver.onScreen)", file: file, line: line)
        driver.checkRunning("waiting for \(title)", file: file, line: line)
        let parts = ["message", "main", "first", "second"].map { part(driver, $0) }
        for (name, found) in zip(["message", "main", "first", "second"], parts) {
            XCTAssertTrue(found.exists, "the \(name) is always there, dimmed when it can't be used", file: file, line: line)
        }
        // The message is as wide as its words, so only its middle stays put.
        return parts.enumerated().map { $0 == 0 ? CGRect(x: 0, y: $1.frame.midY.rounded(), width: 0, height: 0) : $1.frame }
    }

    private func says(_ driver: AppDriver, _ message: String, file: StaticString = #filePath, line: UInt = #line) {
        let found = driver.app.staticTexts.matching(NSPredicate(format: "identifier == 'guided.message' AND label == %@", message)).firstMatch
        XCTAssertTrue(found.waitForExistence(timeout: 10), "the message is not: \(message). \(driver.onScreen)", file: file, line: line)
    }

    func testTheRowIsOnASeriesNewPuzzleAndNotOnHome() throws {
        let driver = AppDriver.launch(environment: try environment(pages: []))
        newPuzzleInManor(driver)
        let row = driver.button(startingWith: "Photograph Step by Step")
        XCTAssertTrue(row.waitForExistence(timeout: 10), "the row is on a series' New Puzzle. \(driver.onScreen)")
        driver.tap("Cancel")
        driver.goBack()
        driver.tap("Add Puzzle")
        XCTAssertTrue(driver.app.buttons["Type In a Puzzle"].waitForExistence(timeout: 10))
        XCTAssertFalse(driver.button(startingWith: "Photograph Step by Step").exists, "a puzzle outside a series has no categories to keep")
        XCTAssertFalse(driver.button(startingWith: "Continue with Photos").exists)
    }

    /// The whole way: two saved categories, one photographed, the clues, a name, and the
    /// puzzle opened. The message and the three buttons stay where they are on every page,
    /// and the app ended in the middle comes back to the same box with what was typed.
    func testAPuzzleFromSavedCategoriesAPhotoAndTheClues() throws {
        let driver = AppDriver.launch(environment: try environment(pages: [Self.things, Self.clues]))
        newPuzzleInManor(driver)
        driver.tap(driver.app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Photograph Step by Step'")), named: "Photograph Step by Step")

        let frames = dock(driver, main: "Take Photo of Category 1")
        says(driver, "Next: category 1")
        XCTAssertFalse(driver.app.buttons["Start Over"].exists, "there is nothing to throw away yet")
        let title = driver.app.staticTexts["New Puzzle, Manor"].firstMatch.frame
        XCTAssertEqual(part(driver, "second").label, "Use Saved")
        XCTAssertEqual(frames[2].width, frames[3].width, accuracy: 1, "the two small buttons are the same size")

        // Saved categories. A double tap on Use All takes the category once and doesn't take it out again.
        part(driver, "second").tap()
        XCTAssertEqual(dock(driver, main: "Take Photo of Category 1"), frames, "on the saved list")
        driver.tap("Use all 3 of People")
        let rooms = driver.app.buttons["Use all 3 of Rooms"]
        XCTAssertTrue(rooms.waitForExistence(timeout: 10), driver.onScreen)
        rooms.doubleTap()
        says(driver, "2 categories are in the puzzle.")
        XCTAssertTrue(driver.app.buttons["Take Rooms out"].exists, driver.onScreen)
        XCTAssertEqual(dock(driver, main: "Take Photo of Category 3"), frames, "with two categories in")

        // A photo of a plain list has no category name: it is asked for, never guessed.
        part(driver, "main").tap()
        says(driver, "The category needs a name.")
        driver.tap("Category name, none yet")
        driver.type("Kitchen Contraptions", into: "Category name")
        driver.tap("Done")
        XCTAssertEqual(dock(driver, main: "Next Category"), frames, "on the category's page")
        XCTAssertTrue(driver.app.staticTexts["Kitchen Contraptions"].exists, "a name of 20 letters is the page's title. \(driver.onScreen)")
        XCTAssertTrue(driver.app.buttons["Map, in this puzzle"].exists, driver.onScreen)

        try endTheAppWithANameHalfTyped(driver, frames)

        // Four where the others have three: all three buttons stay, dimmed, and the message says why.
        says(driver, "4 ticked, and the others have 3. Untick the one that isn't in this puzzle.")
        XCTAssertEqual(dock(driver, main: "Next Category"), frames, "with a wrong number")
        XCTAssertFalse(part(driver, "main").isEnabled)
        driver.tap("Lamp, in this puzzle")
        XCTAssertEqual(dock(driver, main: "Next Category"), frames)
        XCTAssertTrue(part(driver, "main").isEnabled, driver.onScreen)
        XCTAssertEqual(part(driver, "second").label, "Go to Clues")

        // The clues.
        part(driver, "second").tap()
        XCTAssertEqual(dock(driver, main: "Take Photo of the Clues"), frames, "back on the puzzle's page")
        XCTAssertTrue(driver.app.buttons["Start Over"].exists)
        XCTAssertEqual(driver.app.staticTexts["New Puzzle, Manor"].firstMatch.frame, title, "Start Over doesn't move the title")
        XCTAssertTrue(driver.button(startingWith: "Kitchen Contraptions, done, 3 items").exists, driver.onScreen)
        part(driver, "main").tap()
        XCTAssertEqual(dock(driver, main: "Use These 2 Clues"), frames, "on the clues' page")
        XCTAssertTrue(driver.button(startingWith: "Clue 2. Ben never had the Coin today.").exists, driver.onScreen)
        part(driver, "main").tap()

        // The statements, which this puzzle has none of.
        XCTAssertEqual(dock(driver, main: "Take Photo of the Statements"), frames, "after the clues")
        driver.tap("No Statements")

        saveAndOpen(driver, frames)
    }

    /// A started puzzle can be thrown away from every page and from New Puzzle, after a question.
    func testAStartedPuzzleIsStartedOverFromAPageAndFromNewPuzzle() throws {
        let driver = AppDriver.launch(environment: try environment(pages: [Self.things]))
        newPuzzleInManor(driver)
        XCTAssertFalse(driver.button(startingWith: "Start Over with Photos").exists, "nothing was started")
        driver.tap(driver.app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Photograph Step by Step'")), named: "Photograph Step by Step")
        let useAll = "Use all 3 of People"
        func usePeople() {
            _ = dock(driver, main: "Take Photo of Category 1")
            part(driver, "second").tap()
            driver.tap(useAll)
        }
        usePeople()
        driver.tap("Start Over")
        driver.checkSays("People is thrown away. Nothing has been added to Manor yet, so Manor stays as it was.")
        driver.tap("Keep Puzzle")
        says(driver, "1 category is in the puzzle.")
        driver.tap("Start Over")
        driver.tap(driver.app.alerts.buttons.matching(identifier: "Start Over"), named: "Start Over in the alert")
        usePeople()
        driver.tap("Back")
        driver.tap("Close")
        driver.tap("New Puzzle")
        driver.tap(driver.app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Start Over with Photos'")), named: "Start Over with Photos")
        driver.tap(driver.app.alerts.buttons.matching(identifier: "Start Over"), named: "Start Over in the alert")
        _ = dock(driver, main: "Take Photo of Category 1")
        XCTAssertFalse(driver.app.buttons["Start Over"].exists, "nothing is left to throw away")
    }

    /// The app ends while a name is half typed, and comes back to the same box.
    private func endTheAppWithANameHalfTyped(_ driver: AppDriver, _ frames: [CGRect]) throws {
        driver.tap("Add an Item")
        driver.typeAtCursor("Lam", in: "Item name")
        XCTAssertEqual(dock(driver, main: "Next Category"), frames, "the buttons don't ride on the keyboard")
        driver.app.launchEnvironment[Self.pagesKey] = try environment(pages: [Self.clues])[Self.pagesKey]
        driver.startAgain()
        openNewPuzzle(driver)
        let row = driver.button(startingWith: "Continue with Photos")
        XCTAssertTrue(row.waitForExistence(timeout: 10), "the row says there is a puzzle to go on with. \(driver.onScreen)")
        row.tap()
        let typed = driver.fields("Item name").matching(NSPredicate(format: "value == 'Lam'")).firstMatch
        XCTAssertTrue(typed.waitForExistence(timeout: 10), "the same box, with what was typed. \(driver.onScreen)")
        typed.tap()
        driver.app.typeText("p")
        driver.tap("Done")
    }

    /// Saving waits for a name; then the puzzle opens, and Back goes to its series.
    private func saveAndOpen(_ driver: AppDriver, _ frames: [CGRect]) {
        XCTAssertEqual(dock(driver, main: "Save and Open"), frames)
        says(driver, "Type a name for the puzzle to save it.")
        XCTAssertFalse(part(driver, "main").isEnabled)
        driver.type("Supper", into: "Puzzle name")
        says(driver, "3 categories, 3 items each, 2 clues")
        XCTAssertEqual(dock(driver, main: "Save and Open"), frames, "with the keyboard up")
        // The keyboard covers the buttons, so its Done comes first.
        driver.app.typeText("\n")
        XCTAssertTrue(driver.app.keyboards.firstMatch.waitForNonExistence(timeout: 10))
        part(driver, "main").tap()

        // The puzzle opens, and Back goes to its series.
        XCTAssertTrue(part(driver, "main").waitForNonExistence(timeout: 8), "the import closes. \(driver.onScreen)")
        XCTAssertTrue(driver.app.buttons["Next Clue"].waitForExistence(timeout: 8), "the puzzle is open. \(driver.onScreen)")
        driver.goBack()
        XCTAssertTrue(driver.app.buttons["New Puzzle"].waitForExistence(timeout: 10), "Back goes to the series. \(driver.onScreen)")
        XCTAssertTrue(driver.button(startingWith: "Supper").exists, driver.onScreen)
        driver.tap("Categories")
        XCTAssertTrue(driver.app.buttons["Category: Kitchen Contraptions"].waitForExistence(timeout: 10), "the new category is in the series. \(driver.onScreen)")

        // Nothing is left to go on with.
        driver.goBack()
        driver.tap("New Puzzle")
        XCTAssertTrue(driver.button(startingWith: "Photograph Step by Step").waitForExistence(timeout: 10), driver.onScreen)
    }

    /// A photo with no words leaves the person on the step they were at, with the same buttons.
    func testAPhotoWithNoWordsOffersTheSameStepAgain() throws {
        let driver = AppDriver.launch(environment: try environment(pages: [" ", Self.things]))
        newPuzzleInManor(driver)
        driver.tap(driver.app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Photograph Step by Step'")), named: "Photograph Step by Step")
        let frames = dock(driver, main: "Take Photo of Category 1")
        part(driver, "main").tap()
        XCTAssertEqual(dock(driver, main: "Take Photo Again"), frames)
        says(driver, "Next: category 1")
        part(driver, "main").tap()
        says(driver, "The category needs a name.")
        XCTAssertTrue(driver.app.buttons["Map, in this puzzle"].exists, driver.onScreen)
    }
}
