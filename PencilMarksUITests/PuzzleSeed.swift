// The puzzles the walk-through tests of the puzzle screen start with. The
// app reads them from its environment (see `UITestingPuzzle` in the app).

import XCTest

/// A ready puzzle for the app to start with, with marks and clues as asked.
struct PuzzleSeed: Encodable {
    struct Category: Encodable {
        var name: String
        var items: [String]
        var properties: [Property]?
    }

    struct Property: Encodable {
        var name: String
        var values: [String: String] = [:]
    }

    var title: String
    /// Puts the puzzle in a new series, which gives its names icons and the clues less room.
    var series: String?
    /// The names of photos kept in the series. An empty one has no name.
    var photos: [String]?
    var categories: [Category]
    var clues: [String] = []
    var isMade = true
    var matches: [[String]] = []
    var crosses: [[String]] = []
    var done: [Int] = []
    var partlyDone: [Int] = []
    var reading: Int?
    var folder: String?
    var tags: [String]?
    var notes: String?
    var isArchived: Bool?
    var others: [PuzzleSeed]?

    /// Three categories of four, with a clue about two sections.
    static func garden() -> PuzzleSeed {
        PuzzleSeed(title: "Garden Party",
                   categories: [Category(name: "People", items: ["Ada", "Ben", "Cy", "Alexandra Montgomery"]),
                                Category(name: "Rooms", items: ["Library", "Kitchen", "Attic", "Cellar"]),
                                Category(name: "Cakes", items: ["Lemon", "Plum", "Cherry", "Ginger"])],
                   clues: ["Ada does not go with Attic.", "Ben goes with Kitchen.",
                           "No two of these go together: Cy, Library and Lemon.", "Plum goes with Kitchen."])
    }

    /// Four categories of five, reading a clue about three sections with
    /// one clue done and one partly done.
    static func manor() -> PuzzleSeed {
        var seed = PuzzleSeed(
            title: "Manor 15", series: "Manor", categories: [
                Category(name: "People", items: ["Ada", "Ben", "Cy", "Dot", "Alexandra Montgomery"]),
                Category(name: "Rooms", items: ["Library", "Kitchen", "Attic", "Cellar", "Hall"]),
                Category(name: "Things", items: ["Map", "Key", "Lantern", "Teapot", "Bell"]),
                Category(name: "Cakes", items: ["Lemon", "Plum", "Cherry", "Ginger", "Walnut"])
            ],
            clues: ["Cy goes with Lantern.", "Lantern goes with Plum or Walnut.",
                    "No two of these go together: Dot, Library and Cherry.", "Library goes with Bell or Lantern.",
                    "Dot goes with Attic."])
        seed.matches = [["Cy", "Lantern"]]
        seed.done = [1]
        seed.partlyDone = [2]
        seed.reading = 3
        return seed
    }

    /// Six categories of eight, the largest puzzle, whose whole grid has the smallest squares.
    static func large() -> PuzzleSeed {
        var seed = garden()
        seed.clues = []
        seed.categories = ["A", "B", "C", "D", "E", "F"].map { letter in
            Category(name: "Group \(letter)", items: (1...8).map { "\(letter)\($0)" })
        }
        return seed
    }

    /// The manor, whose people have an age and an eye color.
    static func manorWithProperties() -> PuzzleSeed {
        var seed = manor()
        seed.categories[0].properties = [Property(name: "Age", values: ["Ada": "34"]),
                                         Property(name: "Eye color", values: ["Ben": "Violet"])]
        return seed
    }

    /// Three categories of three whose only answer is first with first, second
    /// with second, third with third. Every match but the last is marked.
    static func almostFull(wrong: Bool) -> PuzzleSeed {
        let people = ["Ada", "Ben", "Cy"], rooms = ["Library", "Kitchen", "Attic"], cakes = ["Lemon", "Plum", "Cherry"]
        let marked = wrong ? [rooms[1], rooms[0], rooms[2]] : rooms
        var seed = PuzzleSeed(title: "Small Party",
                              categories: [Category(name: "People", items: people), Category(name: "Rooms", items: rooms),
                                           Category(name: "Cakes", items: cakes)],
                              clues: ["Ada goes with Library.", "Ben goes with Kitchen.", "Library goes with Lemon.",
                                      "Kitchen goes with Plum."])
        seed.matches = zip(people, marked).map { [$0, $1] } + zip(people, cakes).map { [$0, $1] }
            + zip(marked, cakes).dropLast().map { [$0, $1] }
        return seed
    }
}

extension AppDriver {
    /// Starts the app with one puzzle and opens it.
    static func open(_ seed: PuzzleSeed, largestText: Bool = false, environment: [String: String] = [:],
                     file: StaticString = #filePath, line: UInt = #line) throws -> AppDriver {
        let json = String(decoding: try JSONEncoder().encode(seed), as: UTF8.self)
        let driver = launch(largestText: largestText, environment: environment.merging(["UITESTING_PUZZLE": json]) { $1 })
        if let series = seed.series {
            driver.tap(driver.app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", series + ",")),
                       named: series, file: file, line: line)
        }
        driver.openPuzzle(seed.title, file: file, line: line)
        return driver
    }

    /// From the home screen: opens a puzzle by its name.
    func openPuzzle(_ title: String, file: StaticString = #filePath, line: UInt = #line) {
        tap(app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@ AND label CONTAINS 'items each'", title)),
            named: title, file: file, line: line)
        XCTAssertTrue(app.buttons["More"].waitForExistence(timeout: 10), "the puzzle didn't open", file: file, line: line)
    }

    func square(_ names: String) -> XCUIElement { app.buttons[names] }

    /// Checks a square's mark, giving the screen a moment to change.
    func check(_ names: String, is mark: String, file: StaticString = #filePath, line: UInt = #line) {
        let found = app.buttons.matching(NSPredicate(format: "label == %@ AND value == %@", names, mark)).firstMatch
        XCTAssertTrue(found.waitForExistence(timeout: 10), "\(names) is \(square(names).value ?? "missing"), not \(mark)",
                      file: file, line: line)
    }

    /// Checks that some words are on screen.
    func checkSays(_ words: String, file: StaticString = #filePath, line: UInt = #line) {
        let found = app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS %@", words)).firstMatch
        XCTAssertTrue(found.waitForExistence(timeout: 10), "\(words) is not on screen", file: file, line: line)
    }
}
