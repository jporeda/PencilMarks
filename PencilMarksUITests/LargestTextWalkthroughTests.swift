// Walks through the app at the largest text size, which isn't supported for
// now: the scheme and `Tools/test.sh` skip these. Take them back in there, and
// in `AppDriver.textSizes`, when larger text is.

import XCTest

@MainActor
final class LargestTextWalkthroughTests: XCTestCase {
    override func setUp() async throws { continueAfterFailure = false }

    /// At the largest text eight rows don't fit most phones, so a drag up and down moves the squares.
    func testScrollingALargeGridMarksNothing() throws {
        var seed = PuzzleSeed.garden()
        seed.clues = []
        seed.categories = ["A", "B", "C"].map { letter in
            PuzzleSeed.Category(name: "Group \(letter)", items: (1...8).map { "\(letter)\($0)" })
        }
        let driver = try AppDriver.open(seed, largestText: true)
        // The tallest phones have room for all eight.
        if driver.square("A8, B2").frame.maxY <= driver.app.buttons["What Taps Do"].frame.minY { return }
        let before = driver.square("A2, B2").frame.minY
        driver.square("A3, B2").press(forDuration: 0.05, thenDragTo: driver.square("A1, B2"))
        XCTAssertLessThan(driver.square("A2, B2").frame.minY, before - 20, "the squares moved")
        XCTAssertFalse(driver.app.buttons.matching(NSPredicate(format: "value == 'cross' OR value == 'match'"))
            .firstMatch.exists, "nothing was marked")
    }

    func testTheLargestTextPlaysTheWholeGridToo() throws {
        let driver = try AppDriver.open(.garden(), largestText: true)
        driver.tap("Zoom Out")
        for control in ["Names", "Icons", "Section to the Right", "Highlight", "What Taps Do"] {
            XCTAssertTrue(driver.app.buttons[control].waitForExistence(timeout: 10), control)
            XCTAssertTrue(driver.app.buttons[control].isHittable, control)
        }
        driver.tap("Ada, Library")
        driver.check("Ada, Library", is: "cross")
        driver.tap("Section to the Right")
        driver.tap("Zoom in on People and Cakes")
        XCTAssertTrue(driver.app.buttons["Zoom Out"].waitForExistence(timeout: 10))
        XCTAssertTrue(driver.square("Ada, Lemon").exists)
    }

    func testTheLargestTextShowsOneClueAtATime() throws {
        let driver = try AppDriver.open(.garden(), largestText: true)
        driver.checkSays("1 of 4")
        driver.tap("Next Clue")
        driver.checkSays("Clue 2: Ben goes with Kitchen.")
        driver.choose("Match", from: "What Taps Do")
        driver.tap("Ben, Kitchen")
        driver.tap("Cross Out 6 Others")
        driver.check("Ben, Library", is: "cross")
        // A message takes the clue's place until it is tapped.
        driver.tap("Crossed out 6 squares.")
        driver.tap("More for Clue 2")
        driver.tap("Back to Grid")
        driver.checkRunning("coming back from the clue's page")
    }

    func testTheBarShowsTheNameOnceItHasScrolledAwayAndSaveNeedsAName() {
        let driver = AppDriver.launch(largestText: true)
        driver.tap("New Series")
        let save = driver.app.navigationBars["New Series"].buttons["Save"]
        XCTAssertTrue(save.waitForExistence(timeout: 10))
        XCTAssertFalse(save.isEnabled, "an empty name can't be saved")
        driver.typeAtCursor("Alexandra Montgomery", in: "Series name")
        XCTAssertTrue(save.isEnabled)
        save.tap()
        let bar = driver.app.navigationBars["Series"]
        XCTAssertTrue(bar.staticTexts["Series"].waitForExistence(timeout: 10))
        driver.app.swipeUp()
        XCTAssertTrue(bar.staticTexts["Alexandra Montgomery"].waitForExistence(timeout: 10))
        for _ in 0..<3 { driver.app.swipeDown() }
        XCTAssertTrue(bar.staticTexts["Series"].waitForExistence(timeout: 10))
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
        XCTAssertTrue(driver.app.staticTexts["People already has Alexandra Montgomery."].waitForExistence(timeout: 10))
        checkInView("with a repeat's message")
        driver.app.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: 20))
        done.tap()
        driver.tap("Alexandra Montgomery")
        XCTAssertTrue(driver.app.buttons["Return"].firstMatch.waitForExistence(timeout: 10))
        XCTAssertTrue(["Return", "Previous Item", "Next Item"].allSatisfy { driver.app.buttons[$0].firstMatch.isHittable })
        driver.acceptTyping()
        driver.tap("Return")
        driver.tap("Done")
        driver.checkRunning("adding items at the largest text size")
    }
}
