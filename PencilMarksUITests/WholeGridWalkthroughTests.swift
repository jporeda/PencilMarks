// Walks through the whole grid in the running app: playing on it, going to a
// section and back, its corner, and grids that slide.

import XCTest

@MainActor
final class WholeGridWalkthroughTests: XCTestCase {
    override func setUp() async throws { continueAfterFailure = false }

    /// Squares are marked as in one section, and only Zoom and a section leave the whole grid.
    func testTheWholeGridIsPlayedAndZoomGoesToASection() throws {
        let driver = try AppDriver.open(.garden())
        driver.tap("Whole Grid")
        XCTAssertFalse(driver.app.buttons["Whole Grid"].exists, "Zoom is in its place")
        for control in ["Clues", "Matches", "Notes", "Highlight", "What Taps Do", "All Clues", "Next Clue", "Zoom"] {
            XCTAssertTrue(driver.app.buttons[control].firstMatch.isHittable, control)
        }
        for gone in ["Section Above", "View Category", "Cross Out"] { XCTAssertFalse(driver.app.buttons[gone].exists, gone) }
        driver.tap("Ada, Library")
        driver.check("Ada, Library", is: "cross")
        driver.tap("Ada, Library")
        driver.check("Ada, Library", is: "match")
        driver.tap("Lemon, Library")
        XCTAssertTrue(driver.square("Ada, Library").exists, "marking doesn't leave the whole grid")
        driver.tap("Zoom")
        let last = driver.button(startingWith: "Cakes and Rooms, 1 of 16 squares marked")
        XCTAssertTrue(last.waitForExistence(timeout: 10))
        driver.button(startingWith: "People and Cakes, ").tap()
        XCTAssertTrue(driver.square("Ada, Lemon").waitForExistence(timeout: 10))
        XCTAssertFalse(driver.square("Ada, Library").exists)
    }

    /// Titles, icons and names each go on and off by themselves, in any combination, and that is remembered.
    func testTitlesIconsAndNamesGoOnAndOffByThemselves() throws {
        let driver = try AppDriver.open(.manor()), app = driver.app
        driver.tap("Whole Grid")
        XCTAssertTrue(driver.labelSwitch("Titles").waitForExistence(timeout: 10))
        XCTAssertTrue(app.otherElements["Beside the grid"].exists)
        XCTAssertEqual(driver.shownLabels, ["Titles"])
        for (tapped, shown) in [("Names", ["Titles", "Names"]), ("Icons", ["Titles", "Icons", "Names"]), ("Titles", ["Icons", "Names"]),
                                ("Names", ["Icons"]), ("Icons", [])] {
            driver.labelSwitch(tapped).tap()
            XCTAssertEqual(driver.shownLabels, shown, "after \(tapped)")
            XCTAssertEqual(app.buttons["Cellar"].exists, shown.contains("Names") || shown.contains("Icons"), "\(shown)")
        }
        XCTAssertFalse(app.buttons["Things"].exists, "nothing beside the grid can be tapped")
        let bare = driver.square("Ada, Library").frame
        driver.showLabels("Titles", "Icons", "Names")
        XCTAssertLessThan(driver.square("Ada, Library").frame.width, bare.width, "the grid has the room of what is off")
        // They are side by side or over each other, and leave no room between them.
        let frames = AppDriver.labels.map { driver.labelSwitch($0).frame }
        for (one, next) in zip(frames, frames.dropFirst()) {
            XCTAssertLessThanOrEqual(min(abs(one.maxY - next.minY), abs(one.maxX - next.minX)), 1, "\(frames)")
        }
        driver.showLabels("Icons", "Names")
        driver.zoom(to: "People and Cakes")
        driver.tap("Whole Grid")
        XCTAssertTrue(driver.labelSwitch("Icons").waitForExistence(timeout: 10))
        XCTAssertEqual(driver.shownLabels, ["Icons", "Names"], "the choice is remembered")
        driver.tap("Cellar")
        XCTAssertTrue(app.buttons["Edit Cellar"].waitForExistence(timeout: 10), "a name opens its category")
    }

    /// A tap while the grid still moves counts, on the switches and on the squares.
    func testTapsDuringTheMovementCount() throws {
        let driver = try AppDriver.open(.manor())
        driver.tap("Whole Grid")
        let square = driver.square("Ada, Library"), names = driver.labelSwitch("Names")
        XCTAssertTrue(names.waitForExistence(timeout: 10))
        let bare = square.frame
        names.tap(withNumberOfTaps: 2, numberOfTouches: 1)
        XCTAssertEqual(driver.shownLabels, ["Titles"], "on and off again")
        XCTAssertEqual(square.frame, bare, "back where it was")
        names.tap(withNumberOfTaps: 3, numberOfTouches: 1)
        XCTAssertEqual(driver.shownLabels, ["Titles", "Names"], "all three taps count")
        XCTAssertLessThan(square.frame.width, bare.width)
        square.tap()
        XCTAssertNotEqual(square.value as? String, "blank", "the square takes the tap where it is now")
    }

    /// With titles only, a title opens its category in the usual order. With names on it is no button.
    func testATitleOpensItsCategory() throws {
        let driver = try AppDriver.open(.manor()), app = driver.app
        let things = ["Map", "Key", "Lantern", "Teapot", "Bell"], people = ["Ada", "Ben", "Cy", "Dot", "Alexandra Montgomery"]
        driver.tap("Whole Grid")
        let square = driver.square("Ada, Library")
        XCTAssertTrue(square.waitForExistence(timeout: 10))
        let corner = square.frame, top = app.buttons["Things"].firstMatch, side = app.buttons["People"].firstMatch
        XCTAssertGreaterThan(top.frame.width, corner.width * 4.9, "as wide as its section")
        XCTAssertGreaterThan(side.frame.height, corner.height * 4.9, "as high as its section")
        XCTAssertLessThanOrEqual(side.frame.maxX, corner.minX + 0.5)
        XCTAssertLessThanOrEqual(top.frame.maxY, corner.minY + 0.5)
        // Away from the word, near the end of the band.
        top.coordinate(withNormalizedOffset: CGVector(dx: 0.95, dy: 0.5)).tap()
        driver.checkSays("3 of 4")
        XCTAssertEqual(driver.cards(things), things)
        driver.tap("Return")
        side.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.05)).tap()
        driver.checkSays("1 of 4")
        XCTAssertEqual(driver.cards(people), people)
        driver.tap("Return")
        // A square at the edge is still marked.
        app.coordinate(withNormalizedOffset: .zero).withOffset(CGVector(dx: corner.minX + 2, dy: corner.minY + 2)).tap()
        driver.check("Ada, Library", is: "cross")
        // While a section is chosen it only cancels.
        let place = CGVector(dx: side.frame.minX + 1, dy: side.frame.midY)
        driver.tap("Zoom")
        app.coordinate(withNormalizedOffset: .zero).withOffset(place).tap()
        XCTAssertTrue(app.buttons["Zoom"].waitForExistence(timeout: 10))
        XCTAssertFalse(app.buttons["Edit Ada"].exists)
        driver.showLabels("Titles", "Names")
        XCTAssertFalse(app.buttons["Things"].exists)
    }

    /// Every other control is off while a section is chosen, and a tap on it does nothing but end that.
    func testAnyControlOnlyCancelsZoom() throws {
        let driver = try AppDriver.open(.manor()), app = driver.app
        driver.tap("Whole Grid")
        driver.showLabels("Titles", "Names")
        driver.tap("Ada, Library")
        func frames(_ labels: [String]) -> [CGRect] { labels.map { driver.button(startingWith: $0).frame } }
        let controls = ["Matches", "Notes", "Highlight", "Undo", "What Taps Do", "Titles", "Icons", "Names", "Clue 3 done",
                        "Next Section of This Clue", "All Clues", "Previous Clue", "Next Clue", "Help", "More", "Cancel Zoom", "Clue 3 of 5"]
        let before = frames(controls.map { $0 == "Cancel Zoom" ? "Zoom" : $0 })
        let clue = driver.button(startingWith: "Clue 3 of 5").label
        for (control, place) in zip(controls, before) {
            driver.tap("Zoom")
            XCTAssertTrue(app.buttons["Cancel Zoom"].waitForExistence(timeout: 10), control)
            let now = driver.button(startingWith: control).frame
            XCTAssertEqual(now.midX, place.midX, accuracy: 1, "\(control) moved")
            XCTAssertEqual(now.width, place.width, accuracy: 1, "\(control) changed its size")
            app.coordinate(withNormalizedOffset: .zero).withOffset(CGVector(dx: place.midX, dy: place.midY)).tap()
            XCTAssertTrue(app.buttons["Zoom"].waitForExistence(timeout: 10), "\(control) ends it")
            // Nothing else happened: no page, menu or other part, and the mark and the labels are as they were.
            XCTAssertTrue(app.buttons["Clues"].isSelected, control)
            XCTAssertTrue(driver.button(startingWith: clue).isHittable, control)
            XCTAssertEqual(driver.shownLabels, ["Titles", "Names"], control)
            driver.check("Ada, Library", is: "cross")
        }
        // A name beside the grid too.
        let name = app.buttons["Kitchen"].firstMatch.frame
        driver.tap("Zoom")
        app.coordinate(withNormalizedOffset: .zero).withOffset(CGVector(dx: name.midX, dy: name.midY)).tap()
        XCTAssertTrue(app.buttons["Zoom"].waitForExistence(timeout: 10))
        XCTAssertFalse(app.buttons["Edit Kitchen"].exists)
    }

    /// The same while Undo waits for its second tap, with Zoom among them, so that both never wait at once.
    func testAnyTapOnlyCancelsUndo() throws {
        let driver = try AppDriver.open(.manor())
        driver.tap("Whole Grid")
        driver.showLabels("Titles", "Names")
        driver.tap("Ada, Library")
        driver.checkEveryTapCancelsUndo(controls: ["Clues", "Matches", "Notes", "Highlight", "What Taps Do", "Titles", "Icons", "Names", "Zoom",
                                                   "All Clues", "Next Clue", "Help", "More", "Kitchen"], squares: ["Ada, Library", "Ada, Hall"]) {
            XCTAssertTrue(driver.app.buttons["Zoom"].exists)
            XCTAssertTrue(driver.app.buttons["Clues"].isSelected)
            XCTAssertEqual(driver.shownLabels, ["Titles", "Names"])
            driver.check("Ada, Library", is: "cross")
            driver.check("Ada, Hall", is: "blank")
        }
        driver.tap("Zoom")
        XCTAssertTrue(driver.app.buttons["Cancel Zoom"].waitForExistence(timeout: 10))
        XCTAssertFalse(driver.app.buttons["Undo"].isEnabled)
    }

    /// The second tap of a double tap marks nothing in the section that just opened, and ends nothing.
    func testADoubleTapCountsOnce() throws {
        let driver = try AppDriver.open(.garden()), app = driver.app
        driver.tap("Whole Grid")
        app.buttons["Zoom"].doubleTap()
        XCTAssertTrue(app.buttons["Cancel Zoom"].waitForExistence(timeout: 10), "it is still on")
        driver.button(startingWith: "People and Rooms, ").doubleTap()
        XCTAssertTrue(app.buttons["Whole Grid"].waitForExistence(timeout: 10))
        XCTAssertFalse(app.buttons.matching(NSPredicate(format: "value == 'cross' OR value == 'match'")).firstMatch.exists)
    }

    /// Leaving the puzzle ends it.
    func testBackLeavesWhileASectionIsChosen() throws {
        let driver = try AppDriver.open(.garden())
        driver.tap("Whole Grid")
        driver.tap("Zoom")
        driver.goBack()
        driver.openPuzzle("Garden Party")
        XCTAssertFalse(driver.app.buttons["Cancel Zoom"].exists)
    }

    /// Undo on the whole grid takes back marks where they are in view, without moving the grid.
    func testUndoInView() throws {
        let driver = try AppDriver.open(.garden())
        driver.tap("Whole Grid")
        XCTAssertFalse(driver.app.buttons["Undo"].isEnabled)
        let place = driver.square("Ada, Library").frame, undo = driver.app.buttons["Undo"].frame
        driver.tap("Ada, Library")
        driver.tap("Lemon, Cellar")
        for square in ["Lemon, Cellar", "Ada, Library"] {
            driver.tap("Undo")
            driver.checkUndo(isReady: true)
            driver.check(square, is: "cross")
            driver.tap("Undo")
            driver.checkUndo(isReady: false)
            driver.check(square, is: "blank")
        }
        XCTAssertFalse(driver.app.buttons["Undo"].isEnabled)
        XCTAssertEqual(driver.square("Ada, Library").frame, place)
        XCTAssertEqual(driver.app.buttons["Undo"].frame, undo)
    }

    /// A grid that slides goes to what Undo would change at the first tap, and stays there at the second.
    /// Sliding it to look keeps what Undo shows.
    func testUndoOutOfViewSlidesThere() throws {
        let driver = try AppDriver.open(.large())
        driver.tap("Whole Grid")
        driver.tap("A2, B2")
        let place = driver.square("A2, B2").frame
        for _ in 0..<2 { slide(driver, by: CGVector(dx: -0.5, dy: 0)) }
        XCTAssertLessThan(driver.square("A2, B2").frame.maxX, 20, "it is out of view")
        driver.tap("Undo")
        let isBack = expectation(for: NSPredicate { _, _ in abs(driver.square("A2, B2").frame.minX - place.minX) < 1 }, evaluatedWith: nil)
        wait(for: [isBack], timeout: 10)
        driver.check("A2, B2", is: "cross")
        slide(driver, by: CGVector(dx: -0.3, dy: 0))
        driver.checkUndo(isReady: true)
        let slid = driver.square("A2, B2").frame
        driver.tap("Undo")
        driver.check("A2, B2", is: "blank")
        XCTAssertEqual(driver.square("A2, B2").frame.minX, slid.minX, accuracy: 1, "the second tap moves nothing")
        XCTAssertFalse(driver.app.buttons["Undo"].isEnabled)
    }

    private func slide(_ driver: AppDriver, by way: CGVector) {
        let start = CGVector(dx: 0.8, dy: 0.5)
        driver.app.coordinate(withNormalizedOffset: start)
            .press(forDuration: 0.05, thenDragTo: driver.app.coordinate(withNormalizedOffset: CGVector(dx: start.dx + way.dx, dy: start.dy + way.dy)))
    }

    /// The names beside the grid are small, and iOS gives small buttons a larger area to
    /// tap. It must not reach over the squares: each touch there marks one.
    func testSquaresBesideTheNamesTakeTheirOwnTaps() throws {
        let driver = try AppDriver.open(.manor())
        driver.tap("Whole Grid")
        for labels in ["Icons", "Names"] {
            driver.showLabels("Titles", labels)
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
        XCTAssertTrue(driver.app.buttons["Edit Ada"].waitForExistence(timeout: 10), "a name opens its category")
    }

    /// Every button is in a corner the grid leaves empty, beside or above the
    /// squares and not under them, also with a 20-letter name beside the grid.
    func testTheWholeGridsButtonsAreInItsEmptyCorners() throws {
        let driver = try AppDriver.open(.manor())
        driver.tap("Whole Grid")
        let first = driver.square("Ada, Library"), last = driver.square("Bell, Hall")
        XCTAssertTrue(last.waitForExistence(timeout: 10))
        for labels in [[], ["Titles"], ["Titles", "Names"], AppDriver.labels] {
            driver.showLabels(labels)
            for control in ["Clues", "Matches", "Notes", "Zoom", "Highlight", "What Taps Do", "Undo"] + AppDriver.labels {
                let button = driver.button(startingWith: control)
                XCTAssertTrue(button.exists, control)
                let frame = button.frame
                XCTAssertLessThanOrEqual(frame.maxY, last.frame.maxY + 1, "\(control) is not under the grid")
                XCTAssertTrue(frame.minX > last.frame.maxX || (frame.maxX < first.frame.minX && frame.maxY < first.frame.minY),
                              "\(control) is in a corner")
                // The grid's size comes first, which leaves under 44 with names beside it.
                XCTAssertGreaterThanOrEqual(frame.width, 38, control)
                XCTAssertGreaterThanOrEqual(frame.height, AppDriver.labels.contains(control) ? 32 : 38, control)
            }
        }
        let zoom = driver.app.buttons["Zoom"].frame
        let three = ["What Taps Do", "Undo", "Highlight"].map { driver.app.buttons[$0].frame }
        for frame in three {
            XCTAssertGreaterThan(zoom.width * zoom.height, frame.width * frame.height * 1.4, "Zoom is the largest")
            XCTAssertLessThan(zoom.minY, frame.minY, "Zoom is above the three that share its old place")
        }
        let together = three.reduce(CGRect.null) { $0.union($1) }
        XCTAssertLessThan(together.width * together.height, three.reduce(0) { $0 + $1.width * $1.height } * 1.15, "The three are beside each other")
    }

    func testTheMapOfASlidingGridOpensASection() throws {
        let driver = try AppDriver.open(.large()), app = driver.app
        driver.tap("Whole Grid")
        XCTAssertTrue(app.buttons["Zoom"].waitForExistence(timeout: 10))
        // To the middle of the staircase's edge, where the place to the right and below is empty.
        for _ in 0..<3 { slide(driver, by: CGVector(dx: -0.35, dy: -0.18)) }
        let map = app.descendants(matching: .any).matching(NSPredicate(format: "label == 'Map of the grid'"))
            .allElementsBoundByIndex.first { app.frame.insetBy(dx: 20, dy: 60).contains(CGPoint(x: $0.frame.minX + 30, y: $0.frame.minY + 30)) }
        let shown = try XCTUnwrap(map, "a map is in the empty corner")
        // The first section is at the map's top left. It is the open one still, and out of view.
        XCTAssertFalse(app.frame.contains(driver.square("A1, B1").frame))
        shown.coordinate(withNormalizedOffset: CGVector(dx: 0.12, dy: 0.12)).tap()
        let isBack = expectation(for: NSPredicate { _, _ in driver.square("A1, B1").exists && app.frame.insetBy(dx: 0, dy: 100).contains(driver.square("A1, B1").frame) },
                                 evaluatedWith: nil)
        wait(for: [isBack], timeout: 10)
    }

    /// The largest whole grid is larger than the screen: a drag slides it and marks nothing,
    /// choosing a section shows them all, and canceling that leaves the grid where it was.
    func testALargeWholeGridSlides() throws {
        let driver = try AppDriver.open(.large()), app = driver.app
        driver.tap("Whole Grid")
        driver.showLabels("Titles", "Names")
        let before = driver.square("A3, B8").frame.minX
        driver.square("A3, B8").press(forDuration: 0.05, thenDragTo: driver.square("A3, B2"))
        XCTAssertLessThan(driver.square("A3, B8").frame.minX, before - 40, "the squares moved")
        XCTAssertFalse(app.buttons.matching(NSPredicate(format: "value == 'cross' OR value == 'match'")).firstMatch.exists, "nothing was marked")
        let place = driver.square("A3, C1").frame
        driver.tap("Zoom")
        for (row, column) in [("A", "B"), ("A", "F"), ("C", "B"), ("F", "E")] {
            let section = driver.button(startingWith: "Group \(row) and Group \(column), 0 of 64")
            XCTAssertTrue(section.waitForExistence(timeout: 10) && app.frame.contains(section.frame), "\(row) and \(column) is in view")
        }
        driver.tap("Cancel Zoom")
        XCTAssertTrue(driver.square("A3, C1").waitForExistence(timeout: 10))
        XCTAssertEqual(driver.square("A3, C1").frame, place, "the grid is where it was")
        driver.zoom(to: "Group A and Group F")
        driver.tap("A2, F2")
        driver.check("A2, F2", is: "cross")
        driver.tap("Whole Grid")
        XCTAssertTrue(driver.square("A2, F2").waitForExistence(timeout: 10))
        XCTAssertTrue(app.frame.contains(driver.square("A2, F2").frame), "the open section came into view: \(driver.square("A2, F2").frame), \(driver.square("A1, B1").frame)")
    }
}
