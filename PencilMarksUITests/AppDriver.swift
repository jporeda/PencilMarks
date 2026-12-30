// Drives the app the way a person does, for the walk-through tests. Every
// step checks the app is still running, so a crash fails at the step that
// caused it.

import XCTest

/// The app with an empty in-memory store, and the steps the tests share.
@MainActor
struct AppDriver {
    let app: XCUIApplication

    /// Starts the app with nothing saved but what the environment asks for, at the largest text size if asked.
    static func launch(largestText: Bool = false, environment: [String: String] = [:]) -> AppDriver {
        let app = XCUIApplication()
        app.launchEnvironment = environment
        app.launchArguments = ["-uiTestingInMemoryStore"]
        if largestText {
            app.launchArguments += ["-UIPreferredContentSizeCategoryName",
                                    "UICTContentSizeCategoryAccessibilityXXXL"]
        }
        app.launch()
        return AppDriver(app: app)
    }

    /// Ends the app as iOS does to free memory, then starts it again with all it had saved.
    /// Only for an app started with `ownStore`.
    func startAgain() {
        app.terminate()
        app.launchEnvironment["UITESTING_PUZZLE"] = nil
        app.launchArguments.append("-uiTestingKeepStore")
        app.launch()
    }

    /// Whether a walk-through that can run at the largest text size does. Only the standard
    /// size is supported; put `true` back when larger text is.
    static let textSizes = [false]

    /// The environment for a store on disk, which outlives the app.
    static let ownStore = ["UITESTING_STORE_FILE": "walkthrough"]

    func checkRunning(_ step: String, file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertEqual(app.state, .runningForeground, "The app stopped after: \(step)", file: file, line: line)
    }

    /// Taps a button by its exact label, scrolling to reach it.
    func tap(_ label: String, file: StaticString = #filePath, line: UInt = #line) {
        tap(app.buttons.matching(NSPredicate(format: "label == %@", label)), named: label, file: file, line: line)
    }

    /// Taps the first match that is in front. One behind a sheet can have the same label.
    func tap(_ matches: XCUIElementQuery, named name: String, file: StaticString = #filePath, line: UInt = #line) {
        guard let element = reach(matches) else {
            checkRunning("looking for \(name)", file: file, line: line)
            XCTFail("\(name) is not on screen. \(onScreen)", file: file, line: line)
            return
        }
        element.tap()
        checkRunning("tapping \(name)", file: file, line: line)
    }

    /// The buttons, words and typed text on screen, for a failure's message.
    var onScreen: String {
        let typed = app.descendants(matching: .any).matching(NSPredicate(
            format: "elementType == %d OR elementType == %d", XCUIElement.ElementType.textField.rawValue,
            XCUIElement.ElementType.textView.rawValue))
        return "Buttons: \(app.buttons.allElementsBoundByIndex.map(\.label)). "
            + "Words: \(app.staticTexts.allElementsBoundByIndex.map(\.label)). "
            + "Typed: \(typed.allElementsBoundByIndex.map { "\($0.label)=\($0.value ?? "")" })"
    }

    /// The first match that can be tapped now, or within a time in seconds.
    /// Looks before it waits, since XCTest's own waits take at least a second.
    /// `clearOfBar` passes over a row that is partly under the title bar,
    /// where a tap lands on the bar.
    func inFront(_ matches: XCUIElementQuery, within time: TimeInterval, clearOfBar: Bool = false) -> XCUIElement? {
        let end = Date().addingTimeInterval(time)
        repeat {
            if let found = matches.allElementsBoundByIndex.last(where: { $0.exists && $0.isHittable }),
               !(clearOfBar && isUnderBar(found)) { return found }
            RunLoop.current.run(until: Date().addingTimeInterval(0.1))
        } while Date() < end && app.state == .runningForeground
        return nil
    }

    /// Whether a row (anything wide, unlike a bar's own buttons) reaches under the front title bar.
    private func isUnderBar(_ element: XCUIElement) -> Bool {
        let frame = element.frame
        guard frame.width > app.frame.width * 0.6, let bar = app.navigationBars.allElementsBoundByIndex.last else {
            return false
        }
        return frame.minY < bar.frame.maxY
    }

    /// Finds a match, scrolling down and then back up to look for it.
    private func reach(_ matches: XCUIElementQuery) -> XCUIElement? {
        if let found = inFront(matches, within: 1.5, clearOfBar: true) { return found }
        for (start, end, count) in [(0.6, 0.35, 8), (0.35, 0.6, 12)] {
            for _ in 0..<count where app.state == .runningForeground {
                drag(from: start, to: end)
                if let found = inFront(matches, within: 0, clearOfBar: true) { return found }
            }
        }
        return nil
    }

    private func drag(from start: CGFloat, to end: CGFloat) {
        app.coordinate(withNormalizedOffset: CGVector(dx: 0.03, dy: start))
            .press(forDuration: 0.02, thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: 0.03, dy: end)))
    }

    /// Fields with this accessibility label; a name that wraps is a text view.
    func fields(_ label: String) -> XCUIElementQuery {
        let wanted = NSPredicate(format: "label == %@ AND (elementType == %d OR elementType == %d)", label,
                                 XCUIElement.ElementType.textField.rawValue, XCUIElement.ElementType.textView.rawValue)
        return app.descendants(matching: .any).matching(wanted)
    }

    func type(_ text: String, into label: String, file: StaticString = #filePath, line: UInt = #line) {
        tap(fields(label), named: label, file: file, line: line)
        typeAtCursor(text, in: label, file: file, line: line)
    }

    /// Types lines into the field that has the keyboard, with Return after
    /// each. Return goes on its own: sent with the text, letters are lost.
    func typeLines(_ lines: [String], file: StaticString = #filePath, line: UInt = #line) {
        for text in lines {
            if !text.isEmpty { app.typeText(text) }
            app.typeText("\n")
            checkRunning("typing \(text) and Return", file: file, line: line)
        }
    }

    // MARK: Series

    /// From the home screen: makes a series and stays on its page.
    func startSeries(_ name: String) {
        tap("New Series")
        typeAtCursor(name, in: "Series name")
        tap("Save")
    }

    /// From the home screen: makes a series with these categories, then goes back.
    func makeSeries(_ name: String, _ categories: [(String, [String])]) {
        startSeries(name)
        for (category, names) in categories { addCategory(category, names) }
        goBack()
    }

    /// On a series' page: adds a category and its items. Types without
    /// tapping a field first, so the cursor must already be there. The
    /// first names are added with Return, the last by Done.
    func addCategory(_ category: String, _ names: [String]) {
        tap("Add Category")
        typeAtCursor(category, in: "Category name")
        tap("Add Item")
        for name in names {
            typeAtCursor(name, in: "Item name")
            if name != names.last { app.typeText("\n") }
        }
        tap("Done")
        XCTAssertTrue(app.buttons["Import or Take Photo"].waitForExistence(timeout: 10), "back on the category's sheet")
        tap("Done")
        XCTAssertTrue(app.navigationBars["Add Category"].waitForNonExistence(timeout: 10), "the sheet closes")
    }

    /// Pastes a text at the cursor through the field's own menu.
    func paste(_ text: String, in label: String, file: StaticString = #filePath, line: UInt = #line) {
        UIPasteboard.general.string = text
        let field = fields(label).firstMatch
        let item = app.menuItems["Paste"]
        for _ in 0..<3 where !item.exists {
            field.press(forDuration: 1.2)
            _ = item.waitForExistence(timeout: 3)
        }
        XCTAssertTrue(item.exists, "no Paste in \(label)", file: file, line: line)
        item.tap()
        checkRunning("pasting into \(label)", file: file, line: line)
    }

    /// The page about one name, by way of All Clues.
    func openNamePage(_ name: String, file: StaticString = #filePath, line: UInt = #line) {
        tap("All Clues", file: file, line: line)
        tap("Find a Name", file: file, line: line)
        tap(name, file: file, line: line)
    }

    /// An item's card on the Category page, which says its values after its name.
    func card(_ item: String) -> XCUIElement {
        app.staticTexts.matching(NSPredicate(format: "label == %@ OR label BEGINSWITH %@", item, item + ", ")).firstMatch
    }

    /// Items in the order their cards are in, from the top.
    func cards(_ items: [String]) -> [String] {
        XCTAssertTrue(items.first.map { card($0).waitForExistence(timeout: 10) } ?? false, onScreen)
        return items.sorted { card($0).frame.minY < card($1).frame.minY }
    }

    /// On the whole grid: chooses a section to zoom in on.
    func zoom(to section: String, file: StaticString = #filePath, line: UInt = #line) {
        tap("Zoom", file: file, line: line)
        tap(app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", section + ", ")), named: section, file: file, line: line)
        XCTAssertTrue(app.buttons["Zoom Out"].waitForExistence(timeout: 10), "\(section) didn't open. \(onScreen)", file: file, line: line)
    }

    /// Whether Undo has shown what it would change, and waits for the tap that does it.
    func checkUndo(isReady: Bool, after action: String = "a tap on Undo", file: StaticString = #filePath, line: UInt = #line) {
        let undo = app.buttons["Undo"]
        let isSo = XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in undo.isSelected == isReady }, object: nil)
        XCTAssertEqual(XCTWaiter().wait(for: [isSo], timeout: 10), .completed,
                       "After \(action) Undo should \(isReady ? "" : "not ")be ready.", file: file, line: line)
    }

    /// Taps every control and square while Undo waits. Each keeps its place, is off, and only cancels.
    func checkEveryTapCancelsUndo(controls: [String], squares: [String], nothingChanged: () -> Void) {
        let elements = controls.map { ($0, button(startingWith: $0)) }
        let places = elements.map(\.1.frame) + squares.map { square($0).frame }
        for (number, name) in (controls + squares).enumerated() {
            let place = places[number]
            tap("Undo")
            checkUndo(isReady: true)
            if number < controls.count, elements[number].1.exists {
                XCTAssertFalse(elements[number].1.isEnabled, "\(name) should be off")
                XCTAssertEqual(elements[number].1.frame, place, "\(name) moved or changed its size")
            }
            app.coordinate(withNormalizedOffset: .zero).withOffset(CGVector(dx: place.midX, dy: place.midY)).tap()
            checkUndo(isReady: false, after: "a tap on \(name)")
            XCTAssertFalse(app.buttons["Edit Names"].exists, name)
            nothingChanged()
        }
    }

    /// The three switches for what is beside the whole grid, in their order.
    static let labels = ["Titles", "Icons", "Names"]

    /// One of them. The system counts a switch neither as a button nor as one of its own switches.
    func labelSwitch(_ label: String) -> XCUIElement {
        app.descendants(matching: .any).matching(NSPredicate(format: "label == %@ AND value IN {'On', 'Off'}", label)).firstMatch
    }

    /// Which of them is on.
    var shownLabels: [String] { Self.labels.filter { labelSwitch($0).value as? String == "On" } }

    /// Turns on what is wanted beside the whole grid, and the rest off.
    func showLabels(_ wanted: String..., file: StaticString = #filePath, line: UInt = #line) { showLabels(wanted, file: file, line: line) }

    func showLabels(_ wanted: [String], file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertTrue(labelSwitch("Titles").waitForExistence(timeout: 10), file: file, line: line)
        for label in Self.labels where shownLabels.contains(label) != wanted.contains(label) { labelSwitch(label).tap() }
        XCTAssertEqual(shownLabels, Self.labels.filter(wanted.contains), file: file, line: line)
    }

    /// The first button whose label starts this way, or one of the three switches.
    func button(startingWith label: String) -> XCUIElement {
        Self.labels.contains(label) ? labelSwitch(label) : app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", label)).firstMatch
    }

    /// Waits until the named field has the cursor. Keys sent before that go elsewhere.
    func waitForCursor(in label: String, file: StaticString = #filePath, line: UInt = #line) {
        let focused = fields(label).matching(NSPredicate(format: "hasKeyboardFocus == true")).firstMatch
        XCTAssertTrue(focused.waitForExistence(timeout: 10), "\(label) has no cursor. \(onScreen)", file: file, line: line)
    }

    /// Types once the named field has the cursor. Fails if it never does, or
    /// if what was typed does not arrive (a very busy machine can lose keys).
    func typeAtCursor(_ text: String, in label: String, file: StaticString = #filePath, line: UInt = #line) {
        waitForCursor(in: label, file: file, line: line)
        app.typeText(text)
        let filled = fields(label).matching(NSPredicate(format: "value CONTAINS %@", text)).firstMatch
        XCTAssertTrue(filled.waitForExistence(timeout: 10), "\(text) did not arrive in \(label). \(onScreen)", file: file, line: line)
        checkRunning("typing \(text) into \(label)", file: file, line: line)
    }

    /// Taps a button that stands on the keyboard. While a test types, the
    /// simulator takes the keyboard away and brings it back a second later,
    /// and a tap on the button as it moves is lost.
    func tapOverKeyboard(_ label: String, file: StaticString = #filePath, line: UInt = #line) {
        let button = app.buttons[label].firstMatch, keyboard = app.keyboards.firstMatch
        var last = CGRect.null
        for _ in 0..<20 {
            let now = button.exists ? button.frame : .null
            if !now.isNull, now == last, keyboard.exists, now.maxY <= keyboard.frame.minY + 1 { break }
            last = now
            RunLoop.current.run(until: Date().addingTimeInterval(0.3))
        }
        tap(label, file: file, line: line)
    }

    /// Presses the keyboard's Return key where that closes the keyboard, which covers the buttons until then.
    func acceptTyping(file: StaticString = #filePath, line: UInt = #line) {
        app.typeText("\n")
        XCTAssertTrue(app.keyboards.firstMatch.waitForNonExistence(timeout: 10), "the keyboard closes", file: file, line: line)
    }

    func goBack() {
        app.navigationBars.buttons.element(boundBy: 0).tap()
        checkRunning("going back")
    }

    // MARK: Properties

    /// Checks what is filled in for a property on a name's page.
    func value(of property: String, is value: String, file: StaticString = #filePath, line: UInt = #line) {
        let found = app.buttons.matching(NSPredicate(format: "label == %@ AND value == %@", property, value)).firstMatch
        XCTAssertTrue(found.waitForExistence(timeout: 10), "\(property) is not \(value) but \(app.buttons[property].firstMatch.value ?? "gone"). \(onScreen)", file: file, line: line)
    }

    // MARK: Menus

    /// Opens a menu and chooses an item. Opens it again if the first tap
    /// was lost to an animation; never scrolls, which would close it.
    func choose(_ item: String, from menu: String, file: StaticString = #filePath, line: UInt = #line) {
        // The label of a choice with a line under it goes on with that line.
        let items = app.buttons.matching(NSPredicate(format: "label == %@ OR label BEGINSWITH %@", item, item + ","))
        for _ in 0..<2 {
            tap(menu, file: file, line: line)
            if let found = inFront(items, within: 5) {
                found.tap()
                checkRunning("choosing \(item) from \(menu)", file: file, line: line)
                return
            }
        }
        XCTFail("\(item) is not in \(menu): \(app.buttons.allElementsBoundByIndex.map(\.label))", file: file, line: line)
    }
}
