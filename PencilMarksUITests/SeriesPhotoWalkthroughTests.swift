// Walk-through tests of the photos of a series: taking, looking, naming and deleting them, from the series' page and
// from a puzzle. The shutter takes a drawn page, as a simulator has no camera.

import XCTest

@MainActor
final class SeriesPhotoWalkthroughTests: XCTestCase {
    private static let camera = ["UITESTING_CAMERA": "1"]
    private static let longName = "Abcdefghijklmnopqrst"

    override func setUp() { continueAfterFailure = false }

    private func seed(_ photos: [String]) -> PuzzleSeed {
        var seed = PuzzleSeed.manor()
        seed.photos = photos
        return seed
    }

    /// Opens the page of the series, by way of its puzzle.
    private func openSeries(_ photos: [String], environment: [String: String] = camera) throws -> AppDriver {
        let driver = try AppDriver.open(seed(photos), environment: environment)
        driver.goBack()
        XCTAssertTrue(driver.app.buttons["Photos"].waitForExistence(timeout: 10), driver.onScreen)
        return driver
    }

    private func takePhoto(_ driver: AppDriver, accept: String = "Accept") {
        driver.tap(driver.app.buttons.matching(NSPredicate(format: "label IN {'Take Photo', 'Take Picture', 'Shutter'}")), named: "the shutter")
        XCTAssertTrue(driver.app.buttons[accept].waitForExistence(timeout: 20), driver.onScreen)
        driver.app.buttons[accept].tap()
    }

    /// Accept leads to all photos with the new one last, and Back from there to the series.
    func testAPhotoTakenAmongAllPhotosIsTheLast() throws {
        let driver = try openSeries([])
        XCTAssertEqual(driver.app.buttons["Photos"].value as? String, "None yet")
        let height = driver.app.buttons["Photos"].frame.height
        XCTAssertFalse(driver.app.buttons["Take Photo"].exists, "it is on the photos' own pages")
        driver.tap("Photos")
        driver.app.buttons["Take Photo"].doubleTap()
        takePhoto(driver)
        XCTAssertTrue(driver.app.buttons["Photo 1 of 1"].waitForExistence(timeout: 10), driver.onScreen)
        XCTAssertTrue(driver.app.navigationBars["Photos"].exists)
        driver.goBack()
        XCTAssertTrue(driver.app.buttons["Photos"].waitForExistence(timeout: 10))
        XCTAssertEqual(driver.app.buttons["Photos"].value as? String, "1 photo")
        XCTAssertEqual(driver.app.buttons["Photos"].frame.height, height, accuracy: 1, "the row keeps its height")
    }

    func testPhotosAreNamedAndDeletedAndTheNextOneShows() throws {
        let driver = try openSeries(["The Guest List", "", Self.longName])
        driver.tap("Photos")
        driver.tap("The Guest List, photo 1 of 3")
        XCTAssertTrue(driver.app.navigationBars["1 of 3"].waitForExistence(timeout: 10), driver.onScreen)
        driver.tap("Previous Photo")
        driver.tap(Self.longName)
        driver.checkSays("Rename Photo")
        driver.tap("Cancel")
        driver.tap("Previous Photo")
        driver.tap("Add a Name")
        driver.checkSays("Leave it empty for no name.")
        driver.typeAtCursor("Rooms", in: "Photo name")
        driver.tap("Save")
        XCTAssertTrue(driver.app.buttons["Rooms"].waitForExistence(timeout: 10), driver.onScreen)
        driver.choose("Delete Photo", from: "More")
        driver.checkSays("Delete “Rooms”?")
        driver.checkSays("This deletes the photo from the series Manor. You can't undo this.")
        driver.tap("Delete Forever")
        XCTAssertTrue(driver.app.navigationBars["2 of 2"].waitForExistence(timeout: 10), "the one after it shows")
        driver.tap("Back to All Photos")
        XCTAssertTrue(driver.app.buttons["\(Self.longName), photo 2 of 2"].waitForExistence(timeout: 10), driver.onScreen)
    }

    func testCancelInTakeAgainKeepsThePhotoAndZoomIsOnAndOff() throws {
        let driver = try openSeries(["The Guest List"])
        driver.tap("Photos")
        driver.tap("The Guest List, photo 1 of 1")
        XCTAssertTrue(driver.app.buttons["Next Photo"].waitForExistence(timeout: 10))
        XCTAssertFalse(driver.app.buttons["Next Photo"].isEnabled, "off with one photo")
        let frame = driver.app.buttons["Zoom"].frame
        driver.tap("Zoom")
        XCTAssertTrue(driver.app.buttons["Zoom Out"].waitForExistence(timeout: 10))
        XCTAssertEqual(driver.app.buttons["Zoom Out"].frame, frame)
        driver.tap("Zoom Out")
        XCTAssertTrue(driver.app.buttons["Zoom"].waitForExistence(timeout: 10))
        driver.choose("Take Again", from: "More")
        driver.tap("Cancel")
        XCTAssertTrue(driver.app.navigationBars["1 of 1"].waitForExistence(timeout: 10))
        driver.choose("Take Again", from: "More")
        takePhoto(driver)
        XCTAssertTrue(driver.app.navigationBars["1 of 1"].waitForExistence(timeout: 10), "it took the old one's place")
        XCTAssertTrue(driver.app.buttons["The Guest List"].exists)
    }

    /// Taken from an open photo, the new one shows in its place.
    func testAPhotoTakenFromAPhotoShowsAtOnce() throws {
        let driver = try openSeries(["The Guest List"])
        driver.tap("Photos")
        driver.tap("The Guest List, photo 1 of 1")
        let frames = ["Take Photo", "Markup", "Zoom"].map { driver.app.buttons[$0].frame }
        XCTAssertEqual(frames[0].width, frames[2].width, accuracy: 1)
        XCTAssertEqual(frames[0].minY, frames[2].minY, accuracy: 1)
        driver.tap("Take Photo")
        takePhoto(driver)
        XCTAssertTrue(driver.app.navigationBars["2 of 2"].waitForExistence(timeout: 10), driver.onScreen)
    }

    /// What is drawn is kept at Done, thrown away after a question at Cancel, and can be removed.
    func testAPhotoIsDrawnOnAndTheMarkupRemoved() throws {
        let driver = try openSeries(["The Guest List"])
        driver.tap("Photos")
        driver.tap("The Guest List, photo 1 of 1")
        func draw() {
            driver.tap("Markup")
            let canvas = driver.app.descendants(matching: .any)["markupCanvas"].firstMatch
            XCTAssertTrue(canvas.waitForExistence(timeout: 10), driver.onScreen)
            XCTAssertFalse(driver.app.buttons["Undo"].isEnabled)
            canvas.coordinate(withNormalizedOffset: CGVector(dx: 0.3, dy: 0.2))
                .press(forDuration: 0.05, thenDragTo: canvas.coordinate(withNormalizedOffset: CGVector(dx: 0.7, dy: 0.3)))
            XCTAssertTrue(driver.app.buttons["Undo"].isEnabled)
        }
        draw()
        driver.tap("Cancel")
        driver.checkSays("Throw away what you drew?")
        driver.tap("Throw Away")
        XCTAssertTrue(driver.app.navigationBars["1 of 1"].waitForExistence(timeout: 10))
        draw()
        driver.tap("Done")
        XCTAssertTrue(driver.app.navigationBars["1 of 1"].waitForExistence(timeout: 10))
        driver.choose("Remove Markup", from: "More")
        driver.checkSays("Remove the markup?")
        driver.tap(driver.app.alerts.buttons.matching(identifier: "Remove Markup"), named: "Remove Markup in the alert")
        driver.tap("More")
        XCTAssertTrue(driver.app.buttons["Delete Photo"].waitForExistence(timeout: 10))
        XCTAssertFalse(driver.app.buttons["Remove Markup"].exists)
    }

    /// From All Clues the photo last looked at opens, and one button leads back to the list as it was.
    func testAllCluesOpensThePhotoLastLookedAt() throws {
        let driver = try AppDriver.open(seed(["The Guest List", "Rooms", "The Story"]), environment: Self.camera)
        driver.tap("All Clues")
        driver.choose("Series Photos", from: "More")
        driver.checkSays("1 of 3")
        driver.tap("Next Photo")
        driver.checkSays("2 of 3")
        driver.tap("Back to All Clues")
        XCTAssertTrue(driver.app.buttons["Back to Grid"].waitForExistence(timeout: 10))
        driver.choose("Series Photos", from: "More")
        driver.checkSays("2 of 3")
        driver.tap("All Photos")
        let back = driver.app.buttons["Back to All Clues"], take = driver.app.buttons["Take Photo"]
        XCTAssertTrue(back.waitForExistence(timeout: 10))
        XCTAssertEqual(back.frame.width, take.frame.width, accuracy: 1)
        XCTAssertEqual(back.frame.height, take.frame.height, accuracy: 1, "both words fit on one line")
        take.tap()
        takePhoto(driver)
        XCTAssertTrue(driver.app.buttons["Photo 4 of 4"].waitForExistence(timeout: 10), driver.onScreen)
        driver.tap("Back to All Clues")
        driver.tap("Back to Grid")
    }

    func testAPuzzleWithoutASeriesCanBePutInOne() throws {
        let driver = try AppDriver.open(.garden())
        driver.tap("All Clues")
        driver.choose("Series Photos", from: "More")
        driver.checkSays("This puzzle is not in a series")
        driver.tap("Add to a Series")
        driver.typeAtCursor("Parties", in: "Series name")
        driver.tap("Add to New Series")
        driver.tap("Done")
        driver.checkSays("No photos yet")
        driver.tap("Back to All Clues")
        XCTAssertTrue(driver.app.buttons["Back to Grid"].waitForExistence(timeout: 10))
    }

    /// The end of a long list has a row right under the title, and the photo come back from is in view.
    func testThirtyPhotosStopWithARowAtTheTop() throws {
        let driver = try openSeries((1...30).map { $0 % 4 == 0 ? "" : "Page \($0)" })
        driver.tap("Photos")
        XCTAssertTrue(driver.app.buttons["Page 1, photo 1 of 30"].waitForExistence(timeout: 10), driver.onScreen)
        let top = driver.app.buttons["Page 1, photo 1 of 30"].frame.minY
        for _ in 0..<8 { driver.app.swipeUp(velocity: .fast) }
        let last = driver.app.buttons["Page 30, photo 30 of 30"]
        XCTAssertTrue(last.isHittable)
        let tops = driver.app.buttons.matching(NSPredicate(format: "label CONTAINS 'of 30'")).allElementsBoundByIndex.map(\.frame.minY)
        XCTAssertTrue(tops.contains { abs($0 - top) < 1.5 }, "\(top) is not in \(tops)")
        last.tap()
        XCTAssertTrue(driver.app.navigationBars["30 of 30"].waitForExistence(timeout: 10))
        driver.tap("Next Photo")
        XCTAssertTrue(driver.app.navigationBars["1 of 30"].waitForExistence(timeout: 10), "the arrows go round")
        driver.tap("Back to All Photos")
        XCTAssertNotNil(driver.inFront(driver.app.buttons.matching(identifier: "Page 1, photo 1 of 30"), within: 10))
    }

    func testPhotosOfASeriesFromANewerVersionCanOnlyBeLookedAt() throws {
        let driver = try openSeries(["Rooms"], environment: ["UITESTING_NEWER_VERSION": "series"])
        driver.tap("Photos")
        XCTAssertTrue(driver.app.buttons["Take Photo"].waitForExistence(timeout: 10))
        XCTAssertFalse(driver.app.buttons["Take Photo"].isEnabled)
        driver.tap("Rooms, photo 1 of 1")
        XCTAssertTrue(driver.app.buttons["Zoom"].waitForExistence(timeout: 10))
        XCTAssertFalse(driver.app.buttons["Take Photo"].isEnabled || driver.app.buttons["Markup"].isEnabled)
        XCTAssertFalse(driver.app.buttons["Rooms"].isEnabled)
        driver.tap("More")
        XCTAssertTrue(driver.app.buttons["Delete Photo"].waitForExistence(timeout: 10))
        XCTAssertFalse(driver.app.buttons["Delete Photo"].isEnabled)
    }
}
