// Puzzles and phone sizes the tests of the puzzle screen's layout share.

import CoreGraphics
@testable import PencilMarks

/// Makes definitions and room requests like the ones the puzzle screen makes.
@MainActor
enum BoardTest {
    /// Every name is 20 characters, with words as long as real names have.
    static let longNames = ["Alexandra Montgomery", "Bartholomew Winthrop", "Christopher Kingsley",
                            "Dorothea Abernathy X", "Servants' Staircase.", "Mechanical Songbird.",
                            "Grandmother's Locket", "Unfinished Symphony.", "Marmalade Sandwiches",
                            "Philadelphia Station"]

    /// The puzzles the layouts are for. The app makes none with more than 8 items today.
    static let categoryCounts = 3...6
    static let itemCounts = 3...10

    /// The names of a puzzle of the largest size, as a person had it on a phone.
    static let weekend = GridDefinition(categories: [
        PuzzleCategory(name: "Guests", items: ["Ada", "Ben", "Cy", "Dot", "Alexandra Montgomery", "Esme", "Farid", "Gus"]),
        PuzzleCategory(name: "Rooms", items: ["Library", "Kitchen", "Attic", "Cellar", "Hall", "Study", "Nursery",
                                              "Garden Room"]),
        PuzzleCategory(name: "Things", items: ["Map", "Key", "Lantern", "Teapot", "Bell", "Compass", "Umbrella", "Violin"]),
        PuzzleCategory(name: "Cakes", items: ["Lemon", "Plum", "Cherry", "Ginger", "Walnut", "Honey", "Carrot",
                                              "Chocolate"]),
        PuzzleCategory(name: "Hobbies", items: ["Chess", "Painting", "Sailing", "Knitting", "Archery", "Birdwatching",
                                                "Pottery", "Dancing"]),
        PuzzleCategory(name: "Trains", items: ["Early Mail", "Coast Line", "Night Express", "Slow Local", "Royal Scot",
                                               "Blue Arrow", "Market Train", "Sunday Special"])
    ])

    /// The room under the title bar on an iPhone SE (3rd generation), 13 mini, 15, 17 Pro and 17 Pro Max.
    static let phones = [CGSize(width: 375, height: 603), CGSize(width: 375, height: 694),
                         CGSize(width: 390, height: 709), CGSize(width: 402, height: 738),
                         CGSize(width: 440, height: 820)]

    /// Text sizes as the screen measures them, from the smallest to the largest.
    static let scales: [(scale: CGFloat, isLargest: Bool)] = [
        (0.8, false), (1, false), (1.13, false), (1.4, false), (1.67, true), (2.2, true), (3.27, true)
    ]

    static func definition(categories: Int, items: Int, names: [String]? = nil) -> GridDefinition {
        let short = ["Ada", "Ben", "Cy", "Dot", "Eve", "Fay", "Gus", "Hal", "Ida", "Jo"]
        return GridDefinition(categories: (0..<categories).map { category in
            PuzzleCategory(name: "Group \(category)", items: Array((names ?? short).prefix(items)))
        })
    }

    static func room(_ definition: GridDefinition, _ size: CGSize, scale: CGFloat = 1, isLargest: Bool = false,
                     hasIcons: Bool = true) -> PuzzleRoom {
        PuzzleRoom.fit(PuzzleRoomRequest(definition: definition, size: size, hasIcons: hasIcons, textScale: scale,
                                         isLargestText: isLargest), measurer: BoardFonts.measurer(size:))
    }

    /// A puzzle on a phone, and what to say when a test of it fails.
    struct NameCase {
        let request: PuzzleRoomRequest
        let comment: String
        var names: [String] { request.definition.categories[0].items }
    }

    /// Names as people have them, all of 20 letters, one long name first or later, two words each, and two words once.
    static let nameSets: [[String]] = [
        ["Library", "Kitchen", "Lantern", "Conservatory", "Hall", "Study", "Nursery", "Garden Room"],
        longNames,
        ["Alexandra Montgomery", "Ben", "Cy", "Dot", "Eve", "Fay", "Gus", "Hal"],
        ["Ada", "Ben", "Cy", "Dot", "Alexandra Montgomery", "Fay", "Gus", "Hal"],
        ["Early Mail", "Coast Line", "Night Express", "Slow Local", "Royal Scot", "Blue Arrow", "Market Train", "Sunday Special"],
        ["Night Mail", "Owl", "Hen", "Attic", "Bee", "Cat", "Dog", "Elk"]
    ]

    /// The sizes the names are tried in: the least, usual and most items, on small, usual and large phones.
    static let nameCases: [NameCase] = categoryCounts.flatMap { categories in
        [3, 5, 8].flatMap { items in
            [phones[0], phones[2], phones[4]].flatMap { size in
                nameSets.enumerated().map { index, names in
                    NameCase(request: PuzzleRoomRequest(definition: definition(categories: categories, items: items, names: names), size: size,
                                                        hasIcons: true, textScale: 1, isLargestText: false, showsTitles: true),
                             comment: "\(categories)x\(items), \(size), names \(index)")
                }
            }
        }
    }

    /// The room of the whole grid with these labels.
    static func whole(_ request: PuzzleRoomRequest, _ room: PuzzleRoom, _ labels: WholeGridLabels) -> WholeGridRoom {
        guard let whole = WholeGridRoom.each(request: request, room: room)[labels] else { fatalError("no room for \(labels)") }
        return whole
    }
}
