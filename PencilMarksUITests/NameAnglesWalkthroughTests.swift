// Walks through choosing how far the names beside the grid lean.

import XCTest

@MainActor
final class NameAnglesWalkthroughTests: XCTestCase {
    override func setUp() { continueAfterFailure = false }

    private func openPanel(_ driver: AppDriver) {
        driver.choose("Name Angles", from: "More")
        XCTAssertTrue(driver.app.buttons["Best"].waitForExistence(timeout: 10))
    }

    private func slider(_ name: String, in driver: AppDriver) -> XCUIElement { driver.app.sliders[name] }

    private func degrees(_ name: String, in driver: AppDriver) -> Int {
        Int((slider(name, in: driver).value as? String ?? "").replacingOccurrences(of: " degrees", with: "")) ?? -1
    }

    func testTheAnglesOfTheWholeGridAreChosen() throws {
        let driver = try AppDriver.open(.manor()), app = driver.app
        driver.tap("Whole Grid")
        driver.showLabels("Titles")
        let last = driver.square("Bell, Hall")
        XCTAssertTrue(last.waitForExistence(timeout: 10))
        let withoutNames = last.frame
        openPanel(driver)
        // The panel is where the clue is, and over nothing else.
        XCTAssertTrue(slider("Top names", in: driver).exists && slider("Side names", in: driver).exists)
        XCTAssertFalse(app.buttons["Best"].isEnabled, "nothing is chosen yet")
        for control in ["Best", "Done"] {
            XCTAssertGreaterThanOrEqual(app.buttons[control].frame.height, 44)
            XCTAssertGreaterThanOrEqual(app.buttons[control].frame.width, 44)
        }
        let best = (top: degrees("Top names", in: driver), side: degrees("Side names", in: driver))
        XCTAssertGreaterThan(best.top, 0)
        XCTAssertGreaterThan(best.side, 0)

        slider("Top names", in: driver).adjust(toNormalizedSliderPosition: 0)
        XCTAssertLessThan(degrees("Top names", in: driver), 5)
        slider("Side names", in: driver).adjust(toNormalizedSliderPosition: 0)
        XCTAssertLessThan(degrees("Side names", in: driver), 5)
        XCTAssertTrue(app.buttons["Best"].isEnabled)
        app.buttons["Best"].tap()
        XCTAssertEqual(degrees("Top names", in: driver), best.top)
        XCTAssertEqual(degrees("Side names", in: driver), best.side)

        // Done keeps a choice, and the switches are as they were.
        slider("Side names", in: driver).adjust(toNormalizedSliderPosition: 0.2)
        let chosen = degrees("Side names", in: driver)
        XCTAssertLessThan(chosen, best.side)
        app.buttons["Done"].tap()
        XCTAssertTrue(driver.button(startingWith: "All Clues").waitForExistence(timeout: 10))
        XCTAssertEqual(driver.shownLabels, ["Titles"])
        XCTAssertTrue(last.waitForExistence(timeout: 10))
        XCTAssertEqual(last.frame.minX, withoutNames.minX, accuracy: 1)
        openPanel(driver)
        XCTAssertEqual(degrees("Side names", in: driver), chosen)
        XCTAssertEqual(degrees("Top names", in: driver), best.top)
    }

    /// Meanwhile a tap marks nothing, and Back closes the panel and not the puzzle.
    func testTheGridIsOnlyLookedAtMeanwhile() throws {
        let driver = try AppDriver.open(.manor()), app = driver.app
        let square = driver.square("Ada, Library")
        XCTAssertTrue(square.waitForExistence(timeout: 10))
        let place = square.frame
        openPanel(driver)
        XCTAssertFalse(square.exists)
        app.coordinate(withNormalizedOffset: .zero).withOffset(CGVector(dx: place.midX, dy: place.midY)).tap()
        slider("Side names", in: driver).adjust(toNormalizedSliderPosition: 0)
        app.navigationBars.buttons["Back"].tap()
        XCTAssertTrue(square.waitForExistence(timeout: 10))
        XCTAssertEqual(square.value as? String, "blank")
        XCTAssertFalse(app.buttons["Best"].exists)
        XCTAssertLessThan(square.frame.width, place.width + 0.5, "level names take more room")
    }
}
