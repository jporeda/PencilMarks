// The buttons in the empty corner of one section's grid.

import CoreGraphics
@testable import PencilMarks
import Testing

@MainActor
struct BoardCornerTests {
    private static func room(_ request: PuzzleRoomRequest, onlyIcons: Bool, titles: Bool) -> PuzzleRoom {
        var request = request
        (request.showsOnlyIcons, request.showsTitles) = (onlyIcons, titles)
        return PuzzleRoom.fit(request, measurer: BoardFonts.measurer(size:))
    }

    /// The Names button stays under the finger: names and titles going on or off neither move it nor change its size.
    @Test func theNamesButtonIsAtOnePlaceAndClearOfEverything() {
        let numbers = (0..<8).map { "\($0)" }
        let short = [3, 5, 8].map { PuzzleRoomRequest(definition: BoardTest.definition(categories: 4, items: $0, names: numbers), size: BoardTest.phones[2],
                                                      hasIcons: false, textScale: 1, isLargestText: false) }
        for (request, comment) in BoardTest.nameCases.map({ ($0.request, $0.comment) }) + short.map({ ($0, "numbers") }) {
            let rooms = [false, true].flatMap { icons in [false, true].map { Self.room(request, onlyIcons: icons, titles: $0) } }
            let comment = Comment(rawValue: comment)
            #expect(Set(rooms.map { "\($0.board.freeCorner) \($0.sectionBar) \($0.sectionFont) \($0.controls)" }).count == 1, comment)
            for board in rooms.map(\.board) {
                #expect(abs(board.size.height - rooms[0].board.size.height) < 0.01, "the grid's top stays, \(comment)")
                let place = NamesButtonPlace(corner: board.freeCorner), start = (request.size.width - board.size.width) / 2
                #expect(place.touch.contains(place.shown))
                #expect(place.touch.maxX <= start + board.left - (board.lean?.overhang ?? 0) + 0.01, "beside the names on top, \(comment)")
                #expect(place.touch.maxY <= board.top - (board.sideLean?.overhang ?? 0) + 0.01, "over the names at the side, \(comment)")
                #expect(place.touch.width >= 44 && (place.touch.height >= 44 || board.scrollsDown), "\(place.touch), \(comment)")
            }
        }
    }

    /// The arrows fill their box, with room for a finger on the narrowest phone.
    @Test func theArrowsFillTheirBox() {
        for width in [CGFloat(375), 402, 440] {
            let place = ControlPanelMetrics.place(width: width - ControlPanelMetrics.margin * 2, columns: 6)
            let box = CGRect(x: 0, y: 0, width: place * 3 + ControlPanelMetrics.gap * 2, height: 100), pad = ArrowPlaces(box.size)
            let frames = SectionDirection.allCases.map(pad.frame)
            #expect(frames.allSatisfy { min($0.width, $0.height) >= 44 && box.insetBy(dx: -0.01, dy: -0.01).contains($0) })
            for (index, frame) in frames.enumerated() {
                #expect(!frames[(index + 1)...].contains { $0.insetBy(dx: -3.9, dy: -3.9).intersects(frame) }, "a gap between them")
            }
            #expect(pad.frame(of: .left).height == 100 && pad.frame(of: .right).height == 100)
            #expect(pad.frame(of: .up).width > place && pad.frame(of: .up).width == pad.frame(of: .down).width)
        }
    }
}

@MainActor
struct SectionTitlesTests {
    /// Titles show wherever they leave every square in view, and never make a grid slide that didn't.
    @Test func titlesNeverMakeTheSquaresSlide() {
        for categories in 3...6 { for items in 3...8 { for width in [CGFloat(375), 402, 440] {
            var request = PuzzleRoomRequest(definition: BoardTest.definition(categories: categories, items: items),
                                            size: CGSize(width: width, height: width * 1.82), hasIcons: true, textScale: 1, isLargestText: false)
            let plain = PuzzleRoom.fit(request, measurer: BoardFonts.measurer(size:)).board
            request.showsTitles = true
            let titled = PuzzleRoom.fit(request, measurer: BoardFonts.measurer(size:)).board
            let comment: Comment = "\(categories)x\(items), \(width) wide"
            #expect(titled.scrolling.isSubset(of: plain.scrolling), comment)
            if items <= 6, plain.scrolling.isEmpty { #expect(titled.headTitleHeight > 0 && titled.sideTitleWidth > 0, comment) }
        } } }
    }
}

struct CategoryFactsTests {
    private func category(_ name: String, _ items: [String] = ["Ada", "Ben"]) -> PuzzleCategory { PuzzleCategory(name: name, items: items) }

    @Test func onlyWhatIsFilledInShows() throws {
        var list = SeriesList(name: "People", items: ["Ada", "Ben"])
        let age = try list.addProperty("Age"), eyes = try list.addProperty("Eye color")
        try list.setValue("34", of: age.id, for: "Ada")
        let facts = CategoryFacts.list(of: category("People", ["Ben", "Ada", "Cy"]), in: list, puzzleFrom: .now)
        #expect(facts.map(\.item) == ["Ben", "Ada", "Cy"], "in the puzzle's order")
        #expect(facts.map(\.values) == [[], [CategoryFacts.Value(name: "Age", value: "34")], []])
        #expect(eyes.name == "Eye color")
    }

    @Test func everyItemShowsItsValuesInTheOrderOfTheCategory() throws {
        var list = SeriesList(name: "People", items: ["Ada", "Ben"])
        for name in ["Age", "Eye color", "Hobby"] {
            let property = try list.addProperty(name)
            for item in list.items { try list.setValue("\(name) of \(item)", of: property.id, for: item) }
        }
        try list.moveProperty(from: 2, to: 0)
        let facts = CategoryFacts.list(of: category("People"), in: list, puzzleFrom: .now)
        #expect(facts.map { $0.values.map(\.name) } == Array(repeating: ["Hobby", "Age", "Eye color"], count: 2))
        #expect(facts[1].values[0].value == "Hobby of Ben", "a value stays with its property")
    }
}
