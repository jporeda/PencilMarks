// Walks through folders, tags, selecting and archiving on a series' page in
// the running app, and checks that boxes and sheets keep their size.

import XCTest

@MainActor
final class OrganizeWalkthroughTests: XCTestCase {
    override func setUp() async throws { continueAfterFailure = false }

    /// The page of Manor, which has the puzzle Manor 15 and four categories.
    private func openManor(largestText: Bool = false) throws -> AppDriver {
        let json = String(decoding: try JSONEncoder().encode(PuzzleSeed.manor()), as: UTF8.self)
        let driver = AppDriver.launch(largestText: largestText, environment: ["UITESTING_PUZZLE": json])
        driver.tap(driver.app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Manor,'")), named: "Manor")
        return driver
    }

    func testAFolderATagSelectingAndTheArchive() throws {
        let driver = try openManor()
        makeAFolder(driver)
        try moveAndTagInThePuzzlesSheet(driver)
        makeAPuzzleInTheFolder(driver)
        filterByTheTag(driver)
        selectAndArchive(driver)
        deleteTheFolder(driver)
        archiveTheSeries(driver)
    }

    private func puzzle(_ title: String, _ driver: AppDriver) -> XCUIElement { driver.button(startingWith: title + ",") }

    /// Where the box's title and buttons are, which move if it changes size.
    /// The box itself, being modal, may say it is as large as the screen.
    private func nameBoxFrames(_ driver: AppDriver) -> [CGRect] {
        let box = driver.app.descendants(matching: .any)["nameBox"].firstMatch
        return [box.staticTexts["New Folder"], box.buttons["Cancel"], box.buttons["Add"]].map(\.frame)
    }

    private func makeAFolder(_ driver: AppDriver) {
        XCTAssertTrue(driver.button(startingWith: "Continue: Manor 15").waitForExistence(timeout: 10))
        driver.tap("New Folder")
        let box = driver.app.descendants(matching: .any)["nameBox"].firstMatch, add = driver.app.buttons["Add"]
        XCTAssertTrue(box.waitForExistence(timeout: 10))
        let size = nameBoxFrames(driver)
        XCTAssertFalse(add.isEnabled, "a folder needs a name")
        driver.typeAtCursor("Chapter One", in: "Folder name")
        XCTAssertTrue(driver.app.keyboards.firstMatch.waitForExistence(timeout: 10))
        XCTAssertEqual(nameBoxFrames(driver), size, "the box is as large with the keyboard and a name")
        XCTAssertLessThanOrEqual(add.frame.maxY, driver.app.keyboards.firstMatch.frame.minY)
        add.tap()
        driver.checkSays("Added the folder Chapter One.")
        XCTAssertTrue(driver.button(startingWith: "Chapter One, folder, No puzzles yet").waitForExistence(timeout: 10))

        driver.tap("New Folder")
        driver.typeAtCursor("chapter one", in: "Folder name")
        driver.checkSays("Manor already has a folder called Chapter One.")
        XCTAssertFalse(add.isEnabled)
        XCTAssertEqual(nameBoxFrames(driver), size, "a problem doesn't change its size")
        driver.app.typeText("\n")
        XCTAssertTrue(box.exists, "Return does what the button does, and that is off")
        driver.app.typeText(" and the long way home")
        XCTAssertTrue(add.isEnabled)
        XCTAssertEqual(nameBoxFrames(driver), size, "nor does a long name")
        driver.tap("Clear the name")
        driver.typeAtCursor("Chapter Two", in: "Folder name")
        driver.tap("Cancel")
        XCTAssertTrue(box.waitForNonExistence(timeout: 10))
    }

    private func moveAndTagInThePuzzlesSheet(_ driver: AppDriver) throws {
        driver.tap("More for Manor 15")
        let title = driver.app.staticTexts["Tap to change. Saved right away."]
        let archive = driver.app.buttons["Archive"], done = driver.app.buttons["Done"]
        XCTAssertTrue(archive.waitForExistence(timeout: 10))
        let frames = [title, archive, done].map(\.frame)
        driver.value(of: "Not in a Folder", is: "Selected")
        driver.tap("Chapter One")
        driver.value(of: "Chapter One", is: "Selected")
        driver.checkSays("Moved to Chapter One.")
        XCTAssertEqual([title, archive, done].map(\.frame), frames, "a bubble and the Undo bar move nothing")
        // The page behind may have an Undo bar of its own.
        let undo = driver.app.buttons.matching(identifier: "Undo").allElementsBoundByIndex.last
        XCTAssertGreaterThanOrEqual(try XCTUnwrap(undo).frame.minY, archive.frame.maxY, "the bar covers nothing")
        driver.tap("Undo")
        driver.value(of: "Not in a Folder", is: "Selected")
        driver.tap("Chapter One")
        driver.tap("New Tag")
        driver.typeAtCursor("Hard", in: "Tag name")
        driver.tap("Add")
        driver.value(of: "Hard", is: "Selected")
        XCTAssertEqual(title.frame, frames[0], "the sheet keeps its height")
        driver.tap("Rename")
        driver.tap("Clear the name")
        driver.typeAtCursor("Manor 99", in: "Puzzle name")
        driver.tap("Save")
        driver.checkSays("Renamed Manor 15 to Manor 99.")
        driver.tap("Undo")
        driver.tap("Done")
        XCTAssertTrue(driver.button(startingWith: "Chapter One, folder, 1 puzzle, 1 in progress").waitForExistence(timeout: 10))
        XCTAssertFalse(puzzle("Manor 15", driver).exists, "it is in the closed folder")
    }

    /// The app makes one in the folder; typing one in is only opened.
    private func makeAPuzzleInTheFolder(_ driver: AppDriver) {
        let folder = driver.button(startingWith: "Chapter One, folder")
        let place = folder.frame.minY
        folder.tap()
        XCTAssertTrue(puzzle("Manor 15", driver).waitForExistence(timeout: 10), "it opens in place")
        XCTAssertEqual(folder.frame.minY, place, accuracy: 1, "the folder's row doesn't move")
        XCTAssertTrue(puzzle("Manor 15", driver).label.hasSuffix("tags Hard"))
        driver.tap("New Puzzle in Chapter One")
        driver.value(of: "Put it in", is: "Chapter One")
        driver.tap("Make One for Me")
        driver.tap("Make Puzzle")
        XCTAssertTrue(driver.app.buttons["More"].waitForExistence(timeout: 20))
        driver.goBack()
        XCTAssertTrue(driver.button(startingWith: "Chapter One, folder, 2 puzzles, 2 in progress").waitForExistence(timeout: 10),
                      "the folder came through the sheets")
        XCTAssertTrue(puzzle("Manor 1", driver).exists, "it is still open")
    }

    private func filterByTheTag(_ driver: AppDriver) {
        driver.tap("Hard")
        driver.checkSays("1 puzzle tagged Hard")
        XCTAssertTrue(puzzle("Manor 15, Chapter One", driver).exists, "it says which folder it is in")
        XCTAssertFalse(puzzle("Manor 1", driver).exists)
        driver.tap("Show All")
        XCTAssertTrue(driver.button(startingWith: "Chapter One, folder").waitForExistence(timeout: 10))
        driver.choose("Show Folders", from: "Sort")
        XCTAssertTrue(driver.button(startingWith: "Chapter One, folder").waitForNonExistence(timeout: 10))
        driver.choose("Name", from: "Sort")
        driver.checkSays("2 puzzles")
        driver.choose("Show Folders", from: "Sort")
        driver.choose("Last Worked On", from: "Sort")
    }

    private func selectAndArchive(_ driver: AppDriver) {
        driver.tap("Select")
        driver.checkSays("0 selected")
        let bar = driver.app.buttons["Archive"]
        XCTAssertFalse(bar.isEnabled, "nothing is selected")
        driver.tap(driver.app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Chapter One, folder'")), named: "the folder's circle")
        driver.checkSays("2 selected")
        driver.tap("Select None")
        driver.tap("Select All")
        driver.checkSays("2 selected")
        driver.tap("Tags")
        driver.value(of: "Hard", is: "On 1 of 2")
        driver.tap("Hard")
        driver.value(of: "Hard", is: "Selected")
        driver.tap("Undo")
        driver.value(of: "Hard", is: "On 1 of 2")
        driver.tap(driver.app.buttons.matching(identifier: "Done"), named: "Done in the sheet")
        // What was done last in the sheet can still be taken back once it is closed.
        driver.tap("Tags")
        driver.tap("Hard")
        driver.value(of: "Hard", is: "Selected")
        driver.tap(driver.app.buttons.matching(identifier: "Done"), named: "Done in the sheet")
        driver.checkSays("2 selected")
        let undo = driver.app.buttons["Undo"].firstMatch
        XCTAssertTrue(undo.waitForExistence(timeout: 10), driver.onScreen)
        XCTAssertLessThanOrEqual(undo.frame.maxY, driver.app.buttons["Move"].frame.minY, "Undo stands over the bar")
        // By its place: over the selection bar XCTest calls it covered, though a tap there gets through.
        undo.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap()
        XCTAssertTrue(undo.waitForNonExistence(timeout: 10))
        driver.tap("Tags")
        driver.value(of: "Hard", is: "On 1 of 2")
        driver.tap(driver.app.buttons.matching(identifier: "Done"), named: "Done in the sheet")
        driver.tap("Move")
        driver.tap("Not in a Folder")
        driver.checkSays("Moved 2 puzzles to “Not in a Folder”.")
        XCTAssertTrue(driver.app.buttons["More for Chapter One"].waitForExistence(timeout: 10), "moving ends the selecting")
        driver.tap("Undo")
        XCTAssertTrue(driver.button(startingWith: "Chapter One, folder, 2 puzzles").waitForExistence(timeout: 10))

        driver.tap("Select")
        driver.tap(driver.app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Manor 1,'")), named: "Manor 1")
        driver.checkSays("1 selected")
        driver.tap("Archive")
        driver.checkSays("Manor 1 is in the Archive.")
        XCTAssertFalse(puzzle("Manor 1", driver).exists)
        driver.tap("Undo")
        XCTAssertTrue(puzzle("Manor 1", driver).waitForExistence(timeout: 10), "Undo brings it back")
    }

    private func deleteTheFolder(_ driver: AppDriver) {
        driver.choose("Delete Folder", from: "More for Chapter One")
        driver.checkSays("Deleted the folder Chapter One. Its 2 puzzles are now in “Not in a Folder”.")
        XCTAssertTrue(puzzle("Manor 1", driver).waitForExistence(timeout: 10), "its puzzles stay")
        driver.tap("Undo")
        XCTAssertTrue(driver.button(startingWith: "Chapter One, folder, 2 puzzles").waitForExistence(timeout: 10))
        // A choice made in the sheet is asked about once the sheet has gone.
        driver.tap("More for Manor 1")
        driver.tap("Delete")
        driver.tap(driver.app.alerts.buttons.matching(identifier: "Delete Forever"), named: "Delete Forever")
        XCTAssertTrue(puzzle("Manor 1", driver).waitForNonExistence(timeout: 10))
    }

    private func archiveTheSeries(_ driver: AppDriver) {
        driver.choose("Archive Series", from: "Series Options")
        XCTAssertTrue(driver.app.staticTexts["No Series Yet"].waitForExistence(timeout: 10), "it leaves the page and the home screen")
    }

    func testFoldersAndTheNameBoxAtTheLargestTextSize() throws {
        let driver = try openManor(largestText: true)
        driver.tap("New Folder")
        let box = driver.app.descendants(matching: .any)["nameBox"].firstMatch
        XCTAssertTrue(box.waitForExistence(timeout: 10))
        let size = nameBoxFrames(driver)
        driver.typeAtCursor("Alexandra Montgomery", in: "Folder name")
        XCTAssertTrue(driver.app.keyboards.firstMatch.waitForExistence(timeout: 10))
        for button in ["Cancel", "Add"] {
            XCTAssertLessThanOrEqual(driver.app.buttons[button].frame.maxY, driver.app.keyboards.firstMatch.frame.minY, button)
        }
        driver.tap("Add")
        driver.tap("New Folder")
        driver.typeAtCursor("alexandra montgomery", in: "Folder name")
        driver.checkSays("Manor already has a folder called Alexandra Montgomery.")
        XCTAssertEqual(nameBoxFrames(driver), size, "the box keeps its size")
        driver.tap("Cancel")
        driver.tap("Open Alexandra Montgomery")
        driver.tap("New Puzzle in Alexandra Montgomery")
        driver.value(of: "Put it in", is: "Alexandra Montgomery")
        driver.tap("Cancel")
        driver.tap("Select")
        driver.checkSays("0 selected")
        driver.tap("Select All")
        driver.tap("Move")
        driver.tap(driver.app.buttons.matching(NSPredicate(format: "label == 'Alexandra Montgomery, No puzzles yet'")), named: "the folder")
        driver.checkSays("Moved to Alexandra Montgomery.")
        driver.tap("More for Manor 15")
        driver.value(of: "Alexandra Montgomery", is: "Selected")
        driver.tap("Done")
        driver.checkRunning("organizing at the largest text size")
    }
}
