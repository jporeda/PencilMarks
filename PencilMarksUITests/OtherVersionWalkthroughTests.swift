// Walk-throughs of what another device or a newer version of the app wrote:
// the puzzle and series that can only be looked at, and what Options says
// about iCloud.

import XCTest

@MainActor
final class OtherVersionWalkthroughTests: XCTestCase {
    override func setUp() { continueAfterFailure = false }

    private static let newer = "This puzzle was changed in a newer version of Pencil Marks. "
        + "You can look at it, but not change it here. Update the app to work on it."
    private static let unreadable = "A change from another device can't be read on this iPhone. "
        + "Your marks here are kept and nothing is written over them. "
        + "This puzzle can't be changed here for now. Update the app on both devices, then open it again."

    func testAPuzzleFromANewerVersionIsLookedAtAndNotChanged() throws {
        var seed = PuzzleSeed.garden()
        seed.crosses = [["Ben", "Library"]]
        seed.notes = "Ask Ada"
        let driver = try AppDriver.open(seed, environment: ["UITESTING_NEWER_VERSION": "puzzles"])
        let line = lockLine(driver, saying: Self.newer)
        checkEverythingFits(driver, under: line)

        // Looking around works; marking doesn't, and says so to VoiceOver.
        driver.check("Ben, Library", is: "cross")
        XCTAssertFalse(driver.square("Ben, Kitchen").isEnabled, "a square reads as unavailable")
        driver.square("Ben, Kitchen").tap()
        driver.check("Ben, Kitchen", is: "blank")
        driver.tap("Next Clue")
        driver.checkSays("Clue 2 of 4: Ben goes with Kitchen.")
        XCTAssertFalse(driver.app.buttons["Undo"].isEnabled)
        XCTAssertFalse(driver.app.buttons["Clue 2 done"].isEnabled)

        driver.tap("Notes")
        let notes = driver.app.descendants(matching: .any).matching(NSPredicate(format: "label == 'Notes' AND value == 'Ask Ada'"))
        XCTAssertTrue(notes.firstMatch.waitForExistence(timeout: 10), "the notes can be read. \(driver.onScreen)")
        XCTAssertEqual(driver.app.textViews.count, 0, "there is nothing to type notes into")

        driver.tap("More")
        for name in ["Edit Names", "Add to a Series", "Mark as Finished", "Restart Puzzle"] {
            XCTAssertTrue(driver.app.buttons[name].waitForExistence(timeout: 10), name)
            XCTAssertFalse(driver.app.buttons[name].isEnabled, "\(name) is unavailable")
        }
        XCTAssertTrue(driver.app.buttons["Tags"].isEnabled, "organizing is still allowed")
        driver.app.buttons["Tags"].tap()
        driver.tap("Done")

        driver.tap("Clues")
        driver.tap("All Clues")
        _ = lockLine(driver, saying: Self.newer)
        driver.tap("More")
        XCTAssertTrue(driver.app.buttons["Type Clues"].waitForExistence(timeout: 10))
        XCTAssertFalse(driver.app.buttons["Type Clues"].isEnabled)
        XCTAssertTrue(driver.button(startingWith: "Series Photos").isEnabled, "looking is still allowed")
        driver.app.coordinate(withNormalizedOffset: CGVector(dx: 0.1, dy: 0.9)).tap()
        XCTAssertFalse(driver.app.buttons["Set clue 1 to done"].isEnabled)
    }

    /// The change comes through a context of its own, two seconds after the puzzle opens.
    func testAChangeThatCannotBeReadStopsThePuzzleAndKeepsWhatShows() throws {
        var seed = PuzzleSeed.garden()
        seed.crosses = [["Ben", "Library"]]
        let driver = try AppDriver.open(seed, environment: ["UITESTING_OTHER_DEVICE": "unreadable"])
        XCTAssertFalse(driver.app.staticTexts["puzzleLock"].exists, "it opens as any puzzle")
        let line = lockLine(driver, saying: Self.unreadable, within: 15)
        checkEverythingFits(driver, under: line)
        driver.check("Ben, Library", is: "cross")
        driver.square("Ben, Kitchen").tap()
        driver.check("Ben, Kitchen", is: "blank")
        XCTAssertFalse(driver.app.buttons["Undo"].isEnabled)
        XCTAssertFalse(driver.app.alerts.firstMatch.exists, "it is a line, not an alert")
    }

    func testASeriesFromANewerVersionSaysWhyItCannotBeEdited() throws {
        let json = String(decoding: try JSONEncoder().encode(PuzzleSeed.manor()), as: UTF8.self)
        let driver = AppDriver.launch(environment: ["UITESTING_PUZZLE": json, "UITESTING_NEWER_VERSION": "series"])
        driver.tap(driver.app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "Manor,")), named: "Manor")
        driver.checkSays("This series was changed in a newer version of Pencil Marks. "
            + "You can look at it, but not change it here. Update the app to work on it.")
        driver.tap("Series Options")
        XCTAssertTrue(driver.app.buttons["Rename Series"].waitForExistence(timeout: 10))
        XCTAssertFalse(driver.app.buttons["Rename Series"].isEnabled)
        XCTAssertTrue(driver.app.buttons["Archive Series"].isEnabled, "organizing is still allowed")
    }

    /// A test's store is never in iCloud, like a build signed without it.
    func testOptionsSaysWhereThePuzzlesAreKept() {
        let driver = AppDriver.launch()
        driver.tap("Options")
        let line = driver.app.buttons["On this iPhone only"]
        XCTAssertTrue(line.waitForExistence(timeout: 10), driver.onScreen)
        XCTAssertFalse(line.isEnabled, "it is only to read")
        let first = driver.app.buttons["3 Lines"]
        XCTAssertTrue(first.exists, driver.onScreen)
        XCTAssertLessThan(line.frame.minY, first.frame.minY, "it is at the top of the menu")
    }

    /// Follow iPhone at first. A choice counts at once, on sheets too, and is still there after the app was ended.
    func testOptionsChoosesLightOrDark() throws {
        let driver = AppDriver.launch(environment: AppDriver.ownStore), device = XCUIDevice.shared, app = driver.app
        let before = device.appearance
        defer { device.appearance = before }
        func choose(_ title: String, was: String) {
            driver.tap("Options")
            let now = app.buttons[was]
            XCTAssertTrue(now.waitForExistence(timeout: 10), driver.onScreen)
            XCTAssertTrue(now.isSelected, "\(was) is ticked")
            app.buttons[title].tap()
            XCTAssertTrue(now.waitForNonExistence(timeout: 10))
        }
        device.appearance = .light
        try check(app, isDark: false, "follows the device")
        choose("Dark", was: "Follow iPhone")
        try check(app, isDark: true, "dark on a light device")
        driver.tap("Privacy Policy")
        try check(app, isDark: true, "sheets too")
        driver.startAgain()
        try check(app, isDark: true, "remembered")
        device.appearance = .dark
        choose("Light", was: "Dark")
        try check(app, isDark: false, "light on a dark device")
        choose("Follow iPhone", was: "Light")
        try check(app, isDark: true, "follows the device again")
        device.appearance = .light
        try check(app, isDark: false, "and when that changes")
    }

    /// Whether most of the screen is dark, once it had time to change.
    private func check(_ app: XCUIApplication, isDark: Bool, _ comment: String, file: StaticString = #filePath, line: UInt = #line) throws {
        var share = 0.0
        for _ in 0..<10 {
            let image = try XCTUnwrap(app.screenshot().image.cgImage)
            // One small picture of the whole screen, in grey.
            var grey = [UInt8](repeating: 0, count: 32 * 32)
            let context = try XCTUnwrap(CGContext(data: &grey, width: 32, height: 32, bitsPerComponent: 8, bytesPerRow: 32,
                                                  space: CGColorSpaceCreateDeviceGray(), bitmapInfo: CGImageAlphaInfo.none.rawValue))
            context.draw(image, in: CGRect(x: 0, y: 0, width: 32, height: 32))
            share = Double(grey.filter { $0 < 90 }.count) / Double(grey.count)
            if isDark ? share > 0.6 : share < 0.4 { return }
            Thread.sleep(forTimeInterval: 0.5)
        }
        XCTFail("\(comment): \(Int(share * 100))% of the screen is dark", file: file, line: line)
    }

    /// The line with these words, once it shows.
    private func lockLine(_ driver: AppDriver, saying words: String, within time: TimeInterval = 6,
                          file: StaticString = #filePath, line: UInt = #line) -> XCUIElement {
        let found = driver.app.descendants(matching: .any).matching(identifier: "puzzleLock").firstMatch
        XCTAssertTrue(found.waitForExistence(timeout: time), "no line says the puzzle can't be changed. \(driver.onScreen)",
                      file: file, line: line)
        XCTAssertEqual(found.label, words, file: file, line: line)
        return found
    }

    /// The line covers nothing, and the grid and every control are still on screen.
    private func checkEverythingFits(_ driver: AppDriver, under lock: XCUIElement,
                                     file: StaticString = #filePath, line: UInt = #line) {
        let screen = driver.app.windows.firstMatch.frame
        XCTAssertTrue(screen.contains(lock.frame), "the line is cut off: \(lock.frame)", file: file, line: line)
        for name in ["Ben, Library", "Alexandra Montgomery, Cellar", "Undo", "Highlight", "Notes", "Clues",
                     "Matches", "Zoom Out", "Next Clue", "More", "Help"] {
            let element = driver.app.buttons[name].firstMatch
            XCTAssertTrue(element.exists, "\(name) is gone", file: file, line: line)
            XCTAssertTrue(screen.contains(element.frame), "\(name) is off screen: \(element.frame)", file: file, line: line)
            XCTAssertFalse(element.frame.intersects(lock.frame), "the line \(lock.frame) covers \(name) \(element.frame)", file: file, line: line)
        }
    }
}
