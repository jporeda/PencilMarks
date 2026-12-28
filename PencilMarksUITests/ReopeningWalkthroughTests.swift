// Walk-throughs of what must not get lost: the app starting again, and a
// change that couldn't be saved.

import XCTest

@MainActor
final class ReopeningWalkthroughTests: XCTestCase {
    override func setUp() { continueAfterFailure = false }

    func testTheAppStartsAgainOnThePuzzleAsItWas() throws {
        let driver = try AppDriver.open(.garden(), environment: AppDriver.ownStore)
        for _ in 1..<4 { driver.tap("Next Clue") }
        XCTAssertTrue(driver.square("Plum, Kitchen").waitForExistence(timeout: 10))
        driver.tap("Plum, Kitchen")
        driver.check("Plum, Kitchen", is: "cross")

        driver.startAgain()
        XCTAssertTrue(driver.square("Plum, Kitchen").waitForExistence(timeout: 10), "it opens on the puzzle")
        driver.check("Plum, Kitchen", is: "cross")
        driver.checkSays("Cakes and Rooms")
        driver.checkSays("Clue 4 of 4: Plum goes with Kitchen.")
    }

    func testTheAppStartsAgainOnHomeWhenNoPuzzleWasOpen() throws {
        let driver = try AppDriver.open(.garden(), environment: AppDriver.ownStore)
        driver.tap("Plum, Kitchen", afterNextClues: 3)
        driver.goBack()

        driver.startAgain()
        XCTAssertFalse(driver.square("Plum, Kitchen").waitForExistence(timeout: 2), "no puzzle opens by itself")
        driver.openPuzzle("Garden Party")
        driver.check("Plum, Kitchen", is: "cross")
    }

    func testAFailedSaveIsToldOnThePuzzleAndNothingTypedIsLost() throws {
        let driver = try AppDriver.open(.garden(), environment: ["UITESTING_FAILING_NOTES": "lam"])
        driver.tap("Notes")
        try typeNotesThroughAFailedSave(driver)
    }

    /// A page covers the puzzle, so the puzzle's own alert can't show.
    func testAFailedSaveIsToldOnThePageOverThePuzzle() throws {
        let driver = try AppDriver.open(.garden(), environment: ["UITESTING_FAILING_NOTES": "lam"])
        driver.tap("All Clues")
        driver.tap("Notes")
        try typeNotesThroughAFailedSave(driver)
    }

    /// Types "lam", which fails to save, reads why, and types on.
    private func typeNotesThroughAFailedSave(_ driver: AppDriver) throws {
        let notes = driver.app.textViews["Notes"].firstMatch, alert = driver.app.alerts["Couldn't save"]
        XCTAssertTrue(notes.waitForExistence(timeout: 10))
        notes.tap()
        notes.typeText("lam")
        XCTAssertTrue(alert.waitForExistence(timeout: 10), "the failed save is told where the person is")
        alert.buttons["OK"].tap()
        XCTAssertTrue(alert.waitForNonExistence(timeout: 10), "OK puts it away")
        XCTAssertEqual(notes.value as? String, "lam")
        notes.typeText("p")
        XCTAssertEqual(notes.value as? String, "lamp", "nothing typed is lost")
        XCTAssertFalse(alert.waitForExistence(timeout: 1), "the next save works")
    }

    func testAPuzzleOpensWhereItWasLeft() throws {
        let driver = try AppDriver.open(.garden())
        for _ in 1..<4 { driver.tap("Next Clue") }
        XCTAssertTrue(driver.square("Plum, Kitchen").waitForExistence(timeout: 10))
        driver.tap("Plum, Kitchen")
        driver.goBack()
        driver.openPuzzle("Garden Party")
        driver.check("Plum, Kitchen", is: "cross")
        driver.checkSays("Cakes and Rooms")
        driver.checkSays("Clue 4 of 4: Plum goes with Kitchen.")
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
        XCTAssertTrue(driver.app.staticTexts["1 added"].waitForExistence(timeout: 10))
        XCTAssertEqual(driver.fields("Item name").firstMatch.value as? String, "Be")
        driver.tap("Done")
        XCTAssertTrue(driver.app.buttons["Be"].waitForExistence(timeout: 10))
    }
}

private extension AppDriver {
    /// Reads on a number of clues, then taps a square of that clue's section.
    func tap(_ square: String, afterNextClues count: Int) {
        for _ in 0..<count { tap("Next Clue") }
        XCTAssertTrue(self.square(square).waitForExistence(timeout: 10))
        tap(square)
    }
}
