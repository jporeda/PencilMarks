// Walks through the whole grid in the running app: playing on it, going to a
// section and back, its corner, and grids that slide.

import XCTest

@MainActor
final class WholeGridWalkthroughTests: XCTestCase {
    override func setUp() async throws { continueAfterFailure = false }

    /// Squares are marked as in one section, the arrows and marks move the
    /// open section, and only Zoom leaves the whole grid.
    func testTheWholeGridIsPlayedAndZoomGoesToASection() throws {
        let driver = try AppDriver.open(.garden())
        driver.tap("Whole Grid")
        XCTAssertFalse(driver.app.buttons["Whole Grid"].exists, "Zoom is in its place")
        XCTAssertTrue(driver.app.buttons["Zoom in on People and Rooms"].waitForExistence(timeout: 10))
        for control in ["Clues", "Matches", "Notes", "Highlight", "What Taps Do", "All Clues", "Next Clue"] {
            XCTAssertTrue(driver.app.buttons[control].firstMatch.isHittable, control)
        }
        driver.tap("Ada, Library")
        driver.check("Ada, Library", is: "cross")
        driver.tap("Ada, Library")
        driver.check("Ada, Library", is: "match")
        driver.tap("Section to the Right")
        XCTAssertTrue(driver.app.buttons["Zoom in on People and Cakes"].waitForExistence(timeout: 10))
        driver.tap("Lemon, Library")
        XCTAssertTrue(driver.app.buttons["Zoom in on Cakes and Rooms"].waitForExistence(timeout: 10),
                      "the section of the last mark is the open one")
        XCTAssertTrue(driver.square("Ada, Library").exists, "marking doesn't leave the whole grid")
        driver.tap("Zoom in on Cakes and Rooms")
        XCTAssertTrue(driver.app.buttons["Whole Grid"].waitForExistence(timeout: 10))
        XCTAssertFalse(driver.square("Ada, Library").exists)
        XCTAssertTrue(driver.square("Lemon, Library").exists)
    }

    /// Names and Icons are never both on, one can be switched off again, and the choice is remembered.
    func testTheWholeGridShowsNamesOrIcons() throws {
        let driver = try AppDriver.open(.garden())
        driver.tap("Whole Grid")
        let names = driver.app.buttons["Names"], icons = driver.app.buttons["Icons"]
        XCTAssertTrue(names.waitForExistence(timeout: 10))
        XCTAssertFalse(names.isSelected || icons.isSelected, "neither is on at first")
        names.tap()
        XCTAssertTrue(names.isSelected && !icons.isSelected)
        icons.tap()
        XCTAssertTrue(icons.isSelected && !names.isSelected)
        driver.tap("Section to the Right")
        driver.tap("Zoom in on People and Cakes")
        XCTAssertTrue(driver.square("Ada, Lemon").waitForExistence(timeout: 10))
        driver.tap("Whole Grid")
        XCTAssertTrue(icons.waitForExistence(timeout: 10))
        XCTAssertTrue(icons.isSelected, "the choice is remembered")
        icons.tap()
        XCTAssertFalse(names.isSelected || icons.isSelected)
        names.tap()
        driver.tap("Cellar")
        XCTAssertTrue(driver.app.staticTexts["Cellar"].waitForExistence(timeout: 10), "a name opens its page")
    }

    func testTheWholeGridAndTheArrowsOpenOtherSections() throws {
        let driver = try AppDriver.open(.garden())
        driver.tap("Whole Grid")
        driver.tap("Section Below")
        driver.tap("Zoom in on Cakes and Rooms")
        XCTAssertTrue(driver.square("Lemon, Library").waitForExistence(timeout: 10))
        XCTAssertFalse(driver.app.buttons["Section to the Right"].isEnabled, "the staircase ends here")
        XCTAssertFalse(driver.app.buttons["Section Below"].isEnabled)
        for (arrow, square) in [("Section Above", "Ada, Library"), ("Section to the Right", "Ada, Lemon"),
                                ("Section to the Left", "Ada, Library"), ("Section Below", "Lemon, Library")] {
            driver.tap(arrow)
            XCTAssertTrue(driver.square(square).waitForExistence(timeout: 10), arrow)
        }
    }

    /// The names beside the grid are small, and iOS gives small buttons a larger area to
    /// tap. It must not reach over the squares: each touch there marks one.
    func testSquaresBesideTheNamesTakeTheirOwnTaps() throws {
        let driver = try AppDriver.open(.manor())
        driver.tap("Whole Grid")
        for labels in ["Icons", "Names"] {
            driver.tap(labels)
            for square in ["Ada, Library", "Dot, Library", "Ada, Hall", "Bell, Library"] {
                let before = driver.square(square).value as? String
                let frame = driver.square(square).frame
                // Near the edge by the names, where a finger often lands.
                driver.app.coordinate(withNormalizedOffset: .zero)
                    .withOffset(CGVector(dx: frame.minX + 3, dy: frame.minY + 3)).tap()
                let changed = expectation(for: NSPredicate { _, _ in driver.square(square).value as? String != before }, evaluatedWith: nil)
                XCTAssertEqual(XCTWaiter().wait(for: [changed], timeout: 10), .completed,
                               "\(square) isn't marked with \(labels) on. \(driver.onScreen)")
            }
        }
        // The names themselves still open their page.
        driver.app.buttons["Ada"].firstMatch.tap()
        XCTAssertTrue(driver.app.buttons["Back to Grid"].waitForExistence(timeout: 10), "a name opens its page")
    }

    /// Every button is in a corner the grid leaves empty, beside or above the
    /// squares and not under them, also with a 20-letter name beside the grid.
    func testTheWholeGridsButtonsAreInItsEmptyCorners() throws {
        let driver = try AppDriver.open(.manor())
        driver.tap("Whole Grid")
        let first = driver.square("Ada, Library"), last = driver.square("Bell, Hall")
        XCTAssertTrue(last.waitForExistence(timeout: 10))
        let places = ["Names", "Icons"].map { driver.app.buttons[$0].firstMatch.frame }
        for labels in ["Icons", "Names"] {
            driver.tap(labels)
            for (label, place) in zip(["Names", "Icons"], places) where label == labels {
                XCTAssertTrue(driver.app.buttons[label].firstMatch.frame.contains(CGPoint(x: place.midX, y: place.midY)),
                              "\(label) stays under the finger")
            }
            for control in ["Names", "Icons", "Clues", "Matches", "Notes", "Zoom in on People and Rooms", "Highlight", "What Taps Do",
                            "View Category", "Cross Out"] {
                let button = control == "Cross Out" ? driver.button(startingWith: control) : driver.app.buttons[control].firstMatch
                XCTAssertTrue(button.exists, control)
                let frame = button.frame
                XCTAssertLessThanOrEqual(frame.maxY, last.frame.maxY + 1, "\(control) is not under the grid")
                XCTAssertTrue(frame.minX > last.frame.maxX || (frame.maxX < first.frame.minX && frame.maxY < first.frame.minY),
                              "\(control) is in a corner")
                // The grid's size comes first, which leaves a little under 44 with names beside it.
                XCTAssertGreaterThanOrEqual(frame.width, 42.5, control)
                XCTAssertGreaterThanOrEqual(frame.height, 42.5, control)
            }
        }
        for arrow in ["Section Above", "Section Below", "Section to the Left", "Section to the Right"] {
            XCTAssertTrue(driver.app.buttons[arrow].exists, "all four arrows are there")
        }
        // Everything is nearest the thumb, and Zoom beside it.
        let tool = driver.app.buttons["What Taps Do"].firstMatch.frame
        let zoom = driver.app.buttons["Zoom in on People and Rooms"].firstMatch.frame
        XCTAssertTrue(tool.minY > zoom.maxY - 1 || tool.minX > zoom.maxX - 1)
    }

    func testTheMapOfASlidingGridOpensASection() throws {
        var seed = PuzzleSeed.garden()
        seed.clues = []
        seed.categories = ["A", "B", "C", "D", "E", "F"].map { letter in
            PuzzleSeed.Category(name: "Group \(letter)", items: (1...8).map { "\(letter)\($0)" })
        }
        let driver = try AppDriver.open(seed), app = driver.app
        driver.tap("Whole Grid")
        XCTAssertTrue(app.buttons["Section to the Right"].waitForExistence(timeout: 10))
        let first = app.buttons["Section Above"].isEnabled || app.buttons["Section to the Left"].isEnabled
        XCTAssertFalse(first, "it starts at the first section")
        // To the middle of the staircase's edge, where the place to the right and below is empty.
        for step in ["Section to the Right", "Section Below", "Section to the Right", "Section Below"] { driver.tap(step) }
        // The arrows slide no further than they need to, so a finger does.
        for _ in 0..<2 {
            app.coordinate(withNormalizedOffset: CGVector(dx: 0.8, dy: 0.6))
                .press(forDuration: 0.05, thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: 0.45, dy: 0.42)))
        }
        let map = app.descendants(matching: .any).matching(NSPredicate(format: "label == 'Map of the grid'"))
            .allElementsBoundByIndex.first { app.frame.insetBy(dx: 20, dy: 60).contains(CGPoint(x: $0.frame.minX + 30, y: $0.frame.minY + 30)) }
        let shown = try XCTUnwrap(map, "a map is in the empty corner")
        // The first section is at the map's top left.
        shown.coordinate(withNormalizedOffset: CGVector(dx: 0.12, dy: 0.12)).tap()
        XCTAssertTrue(app.buttons["Section Above"].waitForExistence(timeout: 10))
        let isBack = expectation(for: NSPredicate(format: "enabled == false"), evaluatedWith: app.buttons["Section Above"])
        wait(for: [isBack], timeout: 10)
        XCTAssertFalse(app.buttons["Section to the Left"].isEnabled, "the map opened the first section")
    }

    /// The largest whole grid is larger than the screen: a drag slides it,
    /// marks nothing, and the arrows bring a section into view.
    func testALargeWholeGridSlides() throws {
        var seed = PuzzleSeed.garden()
        seed.clues = []
        seed.categories = ["A", "B", "C", "D", "E", "F"].map { letter in
            PuzzleSeed.Category(name: "Group \(letter)", items: (1...8).map { "\(letter)\($0)" })
        }
        let driver = try AppDriver.open(seed)
        driver.tap("Whole Grid")
        driver.tap("Names")
        let before = driver.square("A3, B8").frame.minX
        driver.square("A3, B8").press(forDuration: 0.05, thenDragTo: driver.square("A3, B2"))
        XCTAssertLessThan(driver.square("A3, B8").frame.minX, before - 40, "the squares moved")
        XCTAssertFalse(driver.app.buttons.matching(NSPredicate(format: "value == 'cross' OR value == 'match'"))
            .firstMatch.exists, "nothing was marked")
        for _ in 0..<4 { driver.tap("Section to the Right") }
        driver.tap("A2, F2")
        driver.check("A2, F2", is: "cross")
    }
}
