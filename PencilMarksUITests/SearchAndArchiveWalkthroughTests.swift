// Walks through the Archive, Search and deleting in the running app, and
// checks that pages keep their heights while it does.

import XCTest

@MainActor
final class SearchAndArchiveWalkthroughTests: XCTestCase {
    override func setUp() async throws { continueAfterFailure = false }

    /// Manor with a folder and a tag, and two puzzles of no series.
    private func library() -> PuzzleSeed {
        var manor = PuzzleSeed.manor()
        manor.folder = "Chapter Two"
        manor.tags = ["Hard"]
        var garden = PuzzleSeed.garden()
        garden.notes = "Look at the lantern again."
        manor.others = [garden] + (1...4).map { number in
            var puzzle = PuzzleSeed.manor()
            puzzle.title = "Manor \(number)"
            return puzzle
        }
        return manor
    }

    private func launch(largestText: Bool = false) throws -> AppDriver {
        let json = String(decoding: try JSONEncoder().encode(library()), as: UTF8.self)
        return AppDriver.launch(largestText: largestText, environment: ["UITESTING_PUZZLE": json])
    }

    func testArchiveASeriesAndBringItBack() throws {
        let driver = try launch(), app = driver.app
        let manor = driver.button(startingWith: "Manor,")
        XCTAssertTrue(manor.waitForExistence(timeout: 6))
        let random = app.buttons["Random"].frame
        manor.swipeLeft()
        driver.tap("Archive")
        let undo = app.buttons["Undo"]
        XCTAssertTrue(undo.waitForExistence(timeout: 4), "the bar shows")
        XCTAssertTrue(app.staticTexts["Manor is in the Archive."].exists)
        XCTAssertTrue(manor.waitForNonExistence(timeout: 4))
        XCTAssertEqual(app.buttons["Random"].frame, random, "the bar moves nothing")
        XCTAssertEqual(app.frame.maxY - app.staticTexts["Undo bar"].firstMatch.frame.maxY, 24, accuracy: 30)
        undo.tap()
        XCTAssertTrue(manor.waitForExistence(timeout: 4), "Undo puts it back")
        XCTAssertTrue(undo.waitForNonExistence(timeout: 4))

        manor.swipeLeft()
        driver.tap("Archive")
        driver.tap("Archive, 1 series")
        let row = driver.button(startingWith: "Manor, ")
        XCTAssertTrue(row.waitForExistence(timeout: 4))
        let frame = row.frame, button = app.buttons["Bring Back"].frame
        driver.tap("Bring Back")
        XCTAssertTrue(driver.button(startingWith: "Manor, Back on the home screen").waitForExistence(timeout: 4))
        XCTAssertEqual(driver.button(startingWith: "Manor, ").frame, frame, "the row keeps its size and place")
        XCTAssertEqual(app.buttons["Undo"].frame, button, "Undo is where Bring Back was")
        driver.tap("Undo")
        XCTAssertTrue(app.buttons["Bring Back"].waitForExistence(timeout: 4))
        driver.tap("Bring Back")
        driver.goBack()
        XCTAssertTrue(app.buttons["Archive, Nothing archived"].waitForExistence(timeout: 4))
        XCTAssertTrue(manor.exists)
    }

    func testSearchOpensTheClueAndBackKeepsTheResults() throws {
        let driver = try launch(), app = driver.app
        let home = app.descendants(matching: .any)["Search puzzles, clues, names"].firstMatch
        XCTAssertTrue(home.waitForExistence(timeout: 6))
        home.tap()
        // At a person's pace: results come between the letters, and the keyboard stays.
        driver.typeAtCursor("wal", in: "Search")
        XCTAssertTrue(driver.button(startingWith: "Manor 4, ").waitForExistence(timeout: 6))
        driver.typeAtCursor("n", in: "Search")
        sleep(1)
        driver.typeAtCursor("ut", in: "Search")
        XCTAssertTrue(app.keyboards.firstMatch.exists)
        let result = driver.button(startingWith: "Manor 4, Clue 2: Lantern goes with Plum or Walnut.")
        XCTAssertTrue(result.waitForExistence(timeout: 6), app.debugDescription)
        driver.tap("Show All 5")
        XCTAssertTrue(app.staticTexts["5 puzzles for “walnut”"].waitForExistence(timeout: 4))
        let frame = result.frame
        result.tap()
        XCTAssertTrue(app.buttons["More"].waitForExistence(timeout: 6), "the puzzle opens")
        driver.checkSays("Clue 2 of 5: Lantern goes with Plum or Walnut.")
        driver.goBack()
        XCTAssertTrue(result.waitForExistence(timeout: 4), "Back returns to the results")
        XCTAssertEqual(result.frame, frame, "at the same place")
        XCTAssertEqual(driver.fields("Search").firstMatch.value as? String, "walnut")

        // A note opens the notes.
        driver.tap("Clear")
        driver.type("again", into: "Search")
        driver.tap(app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Garden Party, Note: '")), named: "the note")
        let notes = app.textViews["Notes"]
        XCTAssertTrue(notes.waitForExistence(timeout: 6), "the notes show")
        XCTAssertEqual(notes.value as? String, "Look at the lantern again.")
        driver.goBack()
        driver.tap("Clear")
        driver.type("lantrn", into: "Search")
        driver.checkSays("Nothing for “lantrn”")
        driver.tap("Done")
        XCTAssertTrue(app.buttons["Random"].waitForExistence(timeout: 4), "Done goes back")
        home.tap()
        XCTAssertTrue(driver.fields("Search").firstMatch.waitForExistence(timeout: 4))
        XCTAssertNotEqual(driver.fields("Search").firstMatch.value as? String, "lantrn", "the next search starts empty")
    }

    func testSearchInOneSeriesThenInAllAndSelect() throws {
        let driver = try launch(), app = driver.app
        driver.tap(app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Manor,'")), named: "Manor")
        driver.tap(app.descendants(matching: .any).matching(NSPredicate(format: "label == 'Search in Manor'")), named: "the search field")
        let field = driver.fields("Search").firstMatch
        XCTAssertTrue(field.waitForExistence(timeout: 4))
        let frame = field.frame
        driver.typeAtCursor("lantern", in: "Search")
        XCTAssertTrue(app.staticTexts["Search in Manor"].exists)
        XCTAssertTrue(driver.button(startingWith: "Show All 5").waitForExistence(timeout: 6))
        XCTAssertEqual(field.frame, frame, "the field keeps its size and place while typing")
        XCTAssertFalse(driver.button(startingWith: "Garden Party").exists)
        app.swipeUp()
        driver.tap("Search All Series")
        XCTAssertTrue(driver.button(startingWith: "Show All 6").waitForExistence(timeout: 6))
        XCTAssertEqual(field.value as? String, "lantern", "the words stay")
        XCTAssertEqual(field.frame, frame)

        driver.tap("Show All 6")
        let row = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Garden Party'")).firstMatch
        XCTAssertTrue(row.waitForExistence(timeout: 4))
        let place = row.frame.midY
        driver.tap("Select")
        XCTAssertTrue(app.buttons["Select All"].waitForExistence(timeout: 4))
        XCTAssertEqual(row.frame.midY, place, accuracy: 0.5, "selecting moves no row")
        driver.tap("Select All")
        XCTAssertTrue(app.staticTexts["6 selected"].waitForExistence(timeout: 4))
        let reason = app.staticTexts["Choose puzzles of one series to move them."]
        XCTAssertTrue(reason.exists)
        XCTAssertLessThanOrEqual(reason.frame.maxY, app.buttons["Move"].frame.minY, "it covers no button")
        driver.tap(app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Garden Party'")), named: "Garden Party")
        XCTAssertTrue(app.staticTexts["5 selected"].waitForExistence(timeout: 4))
        // The circle at the row's end takes taps as the words do.
        for count in ["6 selected", "5 selected"] {
            row.coordinate(withNormalizedOffset: CGVector(dx: 1, dy: 0.5)).withOffset(CGVector(dx: -22, dy: 0)).tap()
            XCTAssertTrue(app.staticTexts[count].waitForExistence(timeout: 4), "the circle was tapped")
        }
        driver.tap("Archive")
        XCTAssertTrue(app.staticTexts["5 puzzles are in the Archive."].waitForExistence(timeout: 4))
        XCTAssertTrue(app.buttons.matching(NSPredicate(format: "label ENDSWITH 'Archived'")).firstMatch.waitForExistence(timeout: 6))
        driver.tap("Undo")
        XCTAssertTrue(app.buttons.matching(NSPredicate(format: "label ENDSWITH 'Archived'")).firstMatch.waitForNonExistence(timeout: 6))
        driver.checkRunning("archiving several and taking it back")
    }

    func testDeleteForeverFromTheArchive() throws {
        let driver = try launch(), app = driver.app
        let garden = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Garden Party' AND label CONTAINS 'items each'")).firstMatch
        XCTAssertTrue(garden.waitForExistence(timeout: 6))
        garden.swipeLeft()
        driver.tap("Delete")
        XCTAssertTrue(app.alerts["Delete “Garden Party”?"].waitForExistence(timeout: 4))
        app.alerts.buttons["Archive Instead"].tap()
        XCTAssertTrue(app.staticTexts["Garden Party is in the Archive."].waitForExistence(timeout: 4))
        driver.tap("Archive, 1 puzzle")
        driver.choose("Delete Forever", from: "More for Garden Party")
        let alert = app.alerts["Delete “Garden Party”?"]
        XCTAssertTrue(alert.waitForExistence(timeout: 4))
        XCTAssertFalse(alert.buttons["Archive Instead"].exists, "it is there already")
        alert.buttons["Delete Forever"].tap()
        XCTAssertTrue(app.staticTexts["Nothing in the Archive"].waitForExistence(timeout: 4))
        driver.goBack()
        XCTAssertTrue(app.buttons["Archive, Nothing archived"].waitForExistence(timeout: 4))
        XCTAssertFalse(garden.exists)
        driver.checkRunning("deleting forever")
    }

    func testTheLargestText() throws {
        let driver = try launch(largestText: true), app = driver.app
        driver.tap(app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Archive, '")), named: "Archive")
        XCTAssertTrue(app.staticTexts["Nothing in the Archive"].waitForExistence(timeout: 4))
        driver.goBack()
        app.swipeDown()
        app.swipeDown()
        app.descendants(matching: .any)["Search puzzles, clues, names"].firstMatch.tap()
        driver.typeAtCursor("walnut", in: "Search")
        driver.tap(app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Manor 4, Clue 2'")), named: "the result")
        XCTAssertTrue(app.buttons["More"].waitForExistence(timeout: 6), "the puzzle opens")
    }
}
