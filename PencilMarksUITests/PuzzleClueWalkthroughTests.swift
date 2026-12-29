// Walks through a puzzle's clues in the running app: one at a time in the box
// over the grid, their highlight, and the page of all clues.

import XCTest

@MainActor
final class PuzzleClueWalkthroughTests: XCTestCase {
    override func setUp() async throws { continueAfterFailure = false }

    /// Cleared for this clue only; the next one is highlighted again.
    func testHighlightIsClearedAndComesBack() throws {
        let driver = try AppDriver.open(.garden())
        let highlight = driver.app.buttons["Highlight"]
        func mentioned() -> Int {
            driver.app.buttons.matching(NSPredicate(format: "value == \"in the clue you're reading\"")).count
        }
        XCTAssertTrue(highlight.isSelected)
        XCTAssertEqual(mentioned(), 2)
        driver.tap("Highlight")
        XCTAssertFalse(highlight.isSelected)
        XCTAssertEqual(mentioned(), 0)
        driver.tap("Highlight")
        XCTAssertEqual(mentioned(), 2)
        driver.tap("Highlight")
        driver.tap("Next Clue")
        XCTAssertTrue(highlight.isSelected)
        XCTAssertGreaterThan(mentioned(), 0)
    }

    func testReturnIsAtTheBottomAndCluesAreAddedFromTheTop() throws {
        let driver = try AppDriver.open(.garden())
        driver.openNamePage("Ada")
        // All Clues is under this page, with a Return of its own in the same place.
        driver.checkSays("Properties")
        let back = driver.app.buttons.matching(identifier: "Return").allElementsBoundByIndex.first { $0.isHittable } ?? driver.app.buttons["Return"]
        XCTAssertGreaterThan(back.frame.minY, driver.app.frame.height * 0.8)
        XCTAssertGreaterThan(back.frame.width, driver.app.frame.width * 0.85)
        XCTAssertFalse(driver.app.buttons["Add Clues or Statements"].isHittable)
        driver.tap("Return")
        XCTAssertTrue(driver.app.buttons["Add Clues or Statements"].waitForExistence(timeout: 10))
        XCTAssertLessThan(driver.app.buttons["Add Clues or Statements"].frame.maxY, driver.app.frame.height * 0.2)
        XCTAssertFalse(driver.app.buttons["Type Clues"].exists)
        driver.choose("Type Clues", from: "Add Clues or Statements")
        XCTAssertTrue(driver.app.keyboards.firstMatch.waitForExistence(timeout: 10), "ready to type at once")
        driver.app.typeText("Cy goes with Cellar.\n")
        driver.checkSays("Clue 5: Cy goes with Cellar.")
        driver.choose("Import or Take Photo", from: "Add Clues or Statements")
        XCTAssertTrue(driver.app.navigationBars["Import Clues"].waitForExistence(timeout: 10))
        XCTAssertTrue(driver.app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Choose a Photo'")).firstMatch.exists)
        driver.tap("Cancel")
        driver.tap("Back to Grid")
        driver.checkSays("Clue 1 of 5")
    }

    /// They come after the clues, are true or false, and stay when done clues are hidden.
    func testStatementsFollowTheCluesAndAreTrueOrFalse() throws {
        var seed = PuzzleSeed.garden()
        seed.clues += ["Statement: Cy: Ada took a Lemon to the Library.", "Statement: Ada: Cy is wrong about that."]
        seed.done = [1, 2, 3, 4]
        let driver = try AppDriver.open(seed)
        driver.checkSays("Statement 5 of 6: Cy: Ada took a Lemon to the Library.")
        let isTrue = driver.app.buttons["Statement 5 is true"], isFalse = driver.app.buttons["Statement 5 is false"]
        XCTAssertFalse(driver.app.buttons["Clue 5 done"].exists)
        // About three sections, so all that can be in the row is.
        for button in [isTrue, isFalse, driver.app.buttons["Next Section of This Statement"], driver.app.buttons["All Clues"], driver.app.buttons["Next Clue"]] {
            XCTAssertTrue(button.isHittable)
            XCTAssertGreaterThanOrEqual(button.frame.width, 44)
        }
        XCTAssertLessThanOrEqual(isFalse.frame.maxX, driver.app.buttons["Next Section of This Statement"].frame.minX)
        XCTAssertLessThanOrEqual(driver.app.buttons["Next Section of This Statement"].frame.maxX, driver.app.buttons["All Clues"].frame.minX + 0.5)
        isTrue.tap()
        XCTAssertTrue(isTrue.isSelected && !isFalse.isSelected)
        isFalse.tap()
        XCTAssertTrue(isFalse.isSelected && !isTrue.isSelected)
        driver.checkSays("Statement 5 of 6")
        driver.tap("Next Clue")
        driver.checkSays("Statement 6 of 6")
        driver.tap("All Clues")
        driver.tap("Hide Done Clues (4)")
        XCTAssertFalse(driver.app.buttons["Clue 1: Ada does not go with Attic."].exists)
        XCTAssertTrue(isFalse.exists && isFalse.isSelected)
        driver.choose("Type Statements", from: "Add Clues or Statements")
        XCTAssertTrue(driver.app.keyboards.firstMatch.waitForExistence(timeout: 10))
        driver.app.typeText("Ben: I was asleep.\n")
        driver.checkSays("Statement 7: Ben: I was asleep.")
        driver.choose("Import Statements", from: "Add Clues or Statements")
        XCTAssertTrue(driver.app.navigationBars["Import Statements"].waitForExistence(timeout: 10))
        driver.tap("Cancel")
    }

    func testOneClueAtATimeOpensItsSections() throws {
        let driver = try AppDriver.open(.garden())
        driver.checkSays("Clue 1 of 4: Ada does not go with Attic.")
        XCTAssertFalse(driver.app.buttons["Previous Clue"].isEnabled)
        XCTAssertFalse(driver.app.buttons["Partly Done"].exists)
        driver.tap("Clue 1 done")
        driver.checkSays("Clue 2 of 4")
        XCTAssertFalse(driver.app.buttons["Previous Clue"].isEnabled, "a done clue isn't shown above the grid")
        driver.tap("Next Clue")
        driver.checkSays("Clue 3 of 4")
        let sections = driver.app.buttons["Next Section of This Clue"]
        XCTAssertEqual(sections.value as? String, "People and Rooms, 1 of 3")
        sections.tap()
        XCTAssertEqual(sections.value as? String, "People and Cakes, 2 of 3")
        // The squares are the new section's, not only the name above them.
        driver.tap("Cy, Lemon")
        driver.check("Cy, Lemon", is: "cross")
        driver.checkSays("People and Cakes")
        driver.tap("Previous Clue")
        driver.checkSays("Clue 2 of 4")
        for number in 2...4 { driver.tap("Clue \(number) done") }
        driver.checkSays("Every clue is done.")
        driver.tap("Zoom Out")
        driver.checkSays("Every clue is done.")
        // All Clues has them all, and one made not done again comes back.
        driver.tap("All Clues")
        driver.checkSays("Clue 1: Ada does not go with Attic.")
        driver.tap("Set clue 3 to not done")
        driver.tap("Back to Grid")
        driver.checkSays("Clue 3 of 4")
    }

    func testTheBoxShowsCluesOrNotesAndOpensAllClues() throws {
        let driver = try AppDriver.open(.garden())
        let notes = driver.app.textViews["Notes"]
        XCTAssertTrue(driver.app.buttons["Clues"].isSelected)
        driver.tap("Notes")
        XCTAssertTrue(notes.waitForExistence(timeout: 10))
        notes.tap()
        notes.typeText("Ask Ben")
        driver.tap("Done")
        driver.tap("Matches")
        XCTAssertTrue(driver.app.buttons["Cy, Rooms"].waitForExistence(timeout: 10))
        driver.tap("Return")
        XCTAssertEqual(notes.value as? String, "Ask Ben", "the notes are still there")
        XCTAssertFalse(driver.app.buttons["Matches"].isSelected)
        driver.tap("Clues")
        driver.tap("All Clues")
        driver.tap("Clue 4: Plum goes with Kitchen.")
        driver.checkSays("Clue 4 of 4")
        XCTAssertTrue(driver.square("Plum, Kitchen").waitForExistence(timeout: 10))
    }

    /// The clue box is as high as the largest clue, for every clue, and shows all of each.
    func testTheClueBoxFitsTheLargestClue() throws {
        let driver = try AppDriver.open(.manor()), app = driver.app
        let last = app.buttons["All Clues"].frame
        var least = CGFloat.infinity
        while app.buttons["Previous Clue"].isEnabled { driver.tap("Previous Clue") }
        // The first is done, so it isn't shown here.
        for number in 2...5 {
            let words = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "Clue \(number) of 5")).firstMatch
            XCTAssertTrue(words.waitForExistence(timeout: 10))
            XCTAssertEqual(app.buttons["All Clues"].frame, last, "the box keeps its height at clue \(number)")
            XCTAssertFalse(app.buttons["Rest of the Clue"].exists, "clue \(number) shows whole")
            least = min(least, last.minY - words.frame.maxY)
            if number < 5 { driver.tap("Next Clue") }
        }
        XCTAssertLessThan(least, 5, "no more room than the largest clue takes")
    }

    /// Three lines at first; the home screen's options change it.
    func testAClueScrollsAfterTheChosenLines() throws {
        var seed = PuzzleSeed.garden()
        seed.clues = [Array(repeating: "Ada was never in the Library after dark.", count: 6).joined(separator: " ")]
        let driver = try AppDriver.open(seed), app = driver.app
        let words = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Clue 1 of 1'")).firstMatch
        XCTAssertTrue(app.buttons["Rest of the Clue"].waitForExistence(timeout: 10))
        let top = words.frame.minY, usual = app.buttons["All Clues"].frame.minY - top
        XCTAssertEqual(usual, 72, accuracy: 6, "three lines")
        driver.goBack()
        driver.tap("Options")
        XCTAssertTrue(app.staticTexts["Clue Lines Before Scrolling"].waitForExistence(timeout: 10), "says what the lines are")
        app.buttons["5 Lines"].tap()
        driver.openPuzzle("Garden Party")
        XCTAssertTrue(words.waitForExistence(timeout: 10))
        XCTAssertEqual(app.buttons["All Clues"].frame.minY - words.frame.minY, usual + 41, accuracy: 5, "two lines more")
    }

    /// The words and one row of buttons, however many sections the clue is about, and the same when all are done.
    func testTheClueBoxIsWordsOverOneRow() throws {
        let driver = try AppDriver.open(.manor()), app = driver.app
        let row = ["Clue 3 done", "Next Section of This Clue", "All Clues", "Previous Clue", "Next Clue"].map { app.buttons[$0] }
        for button in row {
            XCTAssertTrue(button.waitForExistence(timeout: 10))
            XCTAssertGreaterThanOrEqual(min(button.frame.height, button.frame.width), 43.9, button.label)
            XCTAssertEqual(button.frame.midY, row[0].frame.midY, accuracy: 1, button.label)
        }
        for (left, right) in zip(row, row.dropFirst()) { XCTAssertLessThanOrEqual(left.frame.maxX, right.frame.minX + 0.5, right.label) }
        XCTAssertFalse(app.buttons["Rest of the Clue"].exists)
        let bar = app.navigationBars.firstMatch.frame.maxY
        XCTAssertLessThan(row[0].frame.maxY - bar, 115, "two lines of words, and the row")
        let before = app.buttons["All Clues"].frame
        for number in 2...5 {
            let words = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "Clue \(number) of 5")).firstMatch
            while !words.exists, app.buttons["Previous Clue"].isEnabled { driver.tap("Previous Clue") }
            while !words.exists, app.buttons["Next Clue"].isEnabled { driver.tap("Next Clue") }
            driver.tap("Clue \(number) done")
        }
        driver.checkSays("Every clue is done.")
        XCTAssertEqual(app.buttons["All Clues"].frame, before)
    }

    /// The largest puzzles leave the clue little room; the way to its sections is always in view.
    func testTheWayToAClueSectionsIsInViewInALargePuzzle() throws {
        var seed = PuzzleSeed.garden()
        let more = (1...4).map { ["\($0)E", "\($0)F", "\($0)G", "\($0)H"] }
        for index in seed.categories.indices { seed.categories[index].items += more[index] }
        for letter in ["K", "L", "M"] {
            seed.categories.append(PuzzleSeed.Category(name: "Group \(letter)", items: (1...8).map { "\(letter)\($0)" }))
        }
        seed.reading = 3
        let driver = try AppDriver.open(seed)
        let button = driver.app.buttons["Next Section of This Clue"]
        XCTAssertTrue(button.waitForExistence(timeout: 10) && button.isHittable)
        while !(button.value as? String ?? "3 of 3").hasSuffix("3 of 3") { button.tap() }
        XCTAssertTrue(driver.square("Lemon, Library").waitForExistence(timeout: 10))
    }
}
