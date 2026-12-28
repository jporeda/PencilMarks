// Measures controls on a series' page and in its sheets before and after a
// tap: what the tap isn't about stays where it is.

import XCTest

@MainActor
final class SteadyLayoutWalkthroughTests: XCTestCase {
    override func setUp() async throws { continueAfterFailure = false }

    /// The page of Manor, with the folder Chapter One. Hard, Cozy and Ash are
    /// used most and are in the row of tags; there is no room for the others.
    private func openManor() throws -> AppDriver {
        var manor = PuzzleSeed.manor()
        manor.folder = "Chapter One"
        manor.tags = ["Hard", "Cozy", "Ash"]
        manor.others = ["Manor 1", "Manor 2", "Manor 3"].enumerated().map { index, title in
            var puzzle = PuzzleSeed.manor()
            puzzle.title = title
            puzzle.tags = [["Hard", "Cozy", "Ash"], ["Hard", "Cozy"], ["Hard", "Quick one", "Train ride"]][index]
            return puzzle
        }
        let json = String(decoding: try JSONEncoder().encode(manor), as: UTF8.self)
        let driver = AppDriver.launch(environment: ["UITESTING_PUZZLE": json])
        driver.tap(driver.app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Manor,'")), named: "Manor")
        XCTAssertTrue(driver.button(startingWith: "Continue: ").waitForExistence(timeout: 6))
        return driver
    }

    /// Where a control is once two looks at it agree.
    private func settledFrame(_ element: XCUIElement, file: StaticString = #filePath, line: UInt = #line) -> CGRect {
        XCTAssertTrue(element.waitForExistence(timeout: 6), "\(element) is missing", file: file, line: line)
        var frame = element.frame
        for _ in 0..<20 {
            RunLoop.current.run(until: Date().addingTimeInterval(0.3))
            let next = element.frame
            if next == frame { return frame }
            frame = next
        }
        XCTFail("\(element) never comes to rest", file: file, line: line)
        return frame
    }

    func testSelectingMovesNoRow() throws {
        let driver = try openManor(), app = driver.app
        driver.tap("Chapter One, folder, 1 puzzle, 1 in progress")
        app.coordinate(withNormalizedOffset: CGVector(dx: 0.03, dy: 0.7))
            .press(forDuration: 0.05, thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: 0.03, dy: 0.45)))
        let rows = ["Chapter One, folder", "Manor 15, ", "Manor 3, "].map { driver.button(startingWith: $0) }
        let before = rows.map { settledFrame($0).midY }
        driver.tap("Select")
        driver.checkSays("0 selected")
        XCTAssertEqual(rows.map { settledFrame($0).midY }, before)
        XCTAssertFalse(app.buttons["New Folder"].isEnabled, "it is there, but off")
        driver.tap("Done")
        XCTAssertEqual(rows.map { settledFrame($0).midY }, before)
        XCTAssertTrue(app.buttons["New Folder"].isEnabled)
    }

    func testAFilterMovesNoTagAndNoButton() throws {
        let driver = try openManor(), app = driver.app
        let chips = ["Hard", "Cozy", "Ash"].map { app.buttons[$0] }
        let controls = chips + [app.buttons["All Tags"], app.buttons["New Folder"], app.buttons["Sort"], app.buttons["Select"]]
        let before = controls.map { settledFrame($0) }
        driver.tap("Cozy")
        driver.checkSays("3 puzzles tagged Cozy")
        XCTAssertEqual(controls.map { settledFrame($0) }, before)
        driver.tap("Show All")
        XCTAssertTrue(driver.button(startingWith: "Chapter One, folder").waitForExistence(timeout: 4))
        XCTAssertEqual(controls.map { settledFrame($0) }, before)

        // One that isn't in the row is named on the button that leads to it.
        driver.tap("All Tags")
        driver.tap("Train ride")
        driver.tap("Done")
        driver.checkSays("1 puzzle tagged Train ride")
        driver.value(of: "All Tags", is: "Train ride")
        XCTAssertEqual(controls.map { settledFrame($0) }, before)
    }

    func testANewTagIsLastUntilTheSheetCloses() throws {
        let driver = try openManor(), app = driver.app
        driver.tap("More for Manor 3")
        XCTAssertTrue(app.buttons["Archive"].waitForExistence(timeout: 4))
        // The page behind has tags with the same names.
        func bubble(_ title: String) -> XCUIElement { driver.inFront(app.buttons.matching(identifier: title), within: 4) ?? app.buttons[title] }
        let titles = ["Ash", "Cozy", "Hard", "Quick one", "Train ride"]
        let before = titles.map { settledFrame(bubble($0)) }
        driver.tap(app.buttons.matching(identifier: "New Tag"), named: "New Tag")
        driver.typeAtCursor("Able", in: "Tag name")
        driver.tap("Add")
        driver.value(of: "Able", is: "Selected")
        XCTAssertEqual(titles.map { settledFrame(bubble($0)) }, before)
        driver.tap("Done")
        driver.tap("More for Manor 3")
        XCTAssertTrue(app.buttons["Archive"].waitForExistence(timeout: 4))
        XCTAssertEqual(settledFrame(bubble("Able")).minX, before[0].minX, accuracy: 1, "by name the next time")
    }

    /// Return in one go with the name, as a fast typist does, and then the button.
    func testTheNameBoxOpensEmptyAfterATagWasMade() throws {
        let driver = try openManor(), app = driver.app
        driver.tap("More for Manor 3")
        let field = driver.fields("Tag name").firstMatch
        for (name, ending) in [("Able", "\n"), ("Brave", "")] {
            driver.tap(app.buttons.matching(identifier: "New Tag"), named: "New Tag")
            XCTAssertTrue(driver.fields("Tag name").matching(NSPredicate(format: "hasKeyboardFocus == true")).firstMatch.waitForExistence(timeout: 4))
            XCTAssertNotEqual(field.value as? String, "Able", "the last name is gone")
            app.typeText(name + ending)
            if ending.isEmpty { driver.tap("Add") }
            XCTAssertTrue(field.waitForNonExistence(timeout: 4))
            driver.value(of: name, is: "Selected")
        }
        driver.tap(app.buttons.matching(identifier: "New Tag"), named: "New Tag")
        XCTAssertTrue(field.waitForExistence(timeout: 4))
        XCTAssertFalse(["Able", "Brave"].contains(field.value as? String ?? ""))
        XCTAssertFalse(app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH 'You already have a tag'")).firstMatch.exists)
    }

    func testTheTagSheetSaysWhatTheMinusMeans() throws {
        let driver = try openManor(), app = driver.app
        driver.tap("Select")
        driver.tap("Select All")
        driver.tap("Tags")
        driver.value(of: "Cozy", is: "On 3 of 4")
        let words = app.staticTexts.matching(NSPredicate(format: "label CONTAINS 'on some of these'")).firstMatch
        let before = settledFrame(words)
        driver.tap(app.buttons.matching(NSPredicate(format: "label == 'Cozy' AND value == 'On 3 of 4'")), named: "Cozy")
        driver.value(of: "Cozy", is: "Selected")
        XCTAssertEqual(settledFrame(words), before)
    }

    func testTheNewPuzzleSheetKeepsItsHeight() throws {
        let driver = try openManor(), app = driver.app
        driver.tap("New Puzzle")
        let title = app.navigationBars["New Puzzle"]
        XCTAssertTrue(title.waitForExistence(timeout: 4))
        let first = title.frame
        let before = settledFrame(title)
        XCTAssertGreaterThan(app.buttons["Scan or Import a Page"].frame.maxY, 0)
        driver.tap("Make One for Me")
        XCTAssertTrue(app.buttons["Make Puzzle"].waitForExistence(timeout: 6))
        XCTAssertEqual(settledFrame(title).minY, before.minY, accuracy: 1, "at first \(first)")
    }

    func testTheMakeSheetNamesTheFolder() throws {
        let driver = try openManor()
        driver.tap("Chapter One, folder, 1 puzzle, 1 in progress")
        driver.tap("New Puzzle in Chapter One")
        driver.tap("Make One for Me")
        XCTAssertTrue(driver.app.buttons["Make Puzzle"].waitForExistence(timeout: 6))
        driver.checkSays("Goes in the folder Chapter One")
        driver.tap("Cancel")
        driver.tap("New Puzzle")
        driver.tap("Make One for Me")
        XCTAssertTrue(driver.app.buttons["Make Puzzle"].waitForExistence(timeout: 6))
        XCTAssertFalse(driver.app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH 'Goes in the folder'")).firstMatch.exists)
    }

    func testWhiteWordsStandOnADarkEnoughBlue() throws {
        let driver = try openManor(), app = driver.app
        let new = app.buttons["New Puzzle"]
        XCTAssertGreaterThanOrEqual(try contrastWithWhite(new), 4.5)
        driver.tap("New Folder")
        driver.typeAtCursor("Chapter Two", in: "Folder name")
        XCTAssertGreaterThanOrEqual(try contrastWithWhite(app.buttons["Add"]), 4.5)
        driver.tap("Cancel")
        driver.tap("New Puzzle")
        driver.tap("Make One for Me")
        let make = app.buttons["Make Puzzle"]
        XCTAssertTrue(make.waitForExistence(timeout: 6))
        XCTAssertGreaterThanOrEqual(try contrastWithWhite(make), 4.5)
    }

    /// How a button's color, taken near its left end, stands out against white.
    private func contrastWithWhite(_ button: XCUIElement) throws -> Double {
        _ = settledFrame(button)
        let image = try XCTUnwrap(button.screenshot().image.cgImage)
        let place = CGRect(x: image.width / 12, y: image.height / 2, width: 1, height: 1)
        let dot = try XCTUnwrap(image.cropping(to: place))
        var parts = [UInt8](repeating: 0, count: 4)
        let context = try XCTUnwrap(CGContext(data: &parts, width: 1, height: 1, bitsPerComponent: 8, bytesPerRow: 4,
                                              space: XCTUnwrap(CGColorSpace(name: CGColorSpace.sRGB)),
                                              bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
        context.draw(dot, in: CGRect(x: 0, y: 0, width: 1, height: 1))
        let linear = parts.prefix(3).map { part -> Double in
            let value = Double(part) / 255
            return value <= 0.04045 ? value / 12.92 : pow((value + 0.055) / 1.055, 2.4)
        }
        return 1.05 / (0.2126 * linear[0] + 0.7152 * linear[1] + 0.0722 * linear[2] + 0.05)
    }
}
