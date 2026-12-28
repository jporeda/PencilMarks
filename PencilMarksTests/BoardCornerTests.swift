// The buttons in the empty corner of one section's grid.

import CoreGraphics
@testable import PencilMarks
import Testing

@MainActor
struct BoardCornerTests {
    @Test func bothButtonsAreThereOnlyWhereAFingerHitsThem() {
        let wide = BoardCorner(size: CGSize(width: 100, height: 100))
        #expect(wide.holdsHighlight && min(wide.button.width, wide.button.height) >= BoardCorner.least)
        let low = BoardCorner(size: CGSize(width: 110, height: 50))
        #expect(low.holdsHighlight && !low.isStacked)
        let narrow = BoardCorner(size: CGSize(width: 50, height: 110))
        #expect(narrow.holdsHighlight && narrow.isStacked)
        let small = BoardCorner(size: CGSize(width: 38, height: 38))
        #expect(!small.holdsHighlight && small.button == CGSize(width: 35, height: 35))
    }

    /// The buttons never reach over a name or a square.
    @Test func theButtonsStayInTheCorner() {
        for categories in 3...6 { for items in 3...8 { for width in [CGFloat(375), 402, 440] {
            let definition = BoardTest.definition(categories: categories, items: items)
            let board = BoardTest.room(definition, CGSize(width: width, height: width * 1.82)).board, corner = board.corner
            let count: CGFloat = corner.holdsHighlight ? 2 : 1, gap = BoardCorner.between * (count - 1)
            let size = corner.isStacked ? CGSize(width: corner.button.width, height: corner.button.height * count + gap)
                : CGSize(width: corner.button.width * count + gap, height: corner.button.height)
            #expect(size.width <= board.left && size.height <= board.top, "\(categories)x\(items), \(width) wide")
        } } }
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

    @Test func theTappedItemIsFirstAndTheOthersKeepTheirOrder() {
        #expect(CategoryFacts.order(count: 5, first: 2) == [2, 0, 1, 3, 4])
        #expect(CategoryFacts.order(count: 5, first: 0) == [0, 1, 2, 3, 4])
        #expect(CategoryFacts.order(count: 5, first: nil) == [0, 1, 2, 3, 4], "another category")
        #expect(CategoryFacts.order(count: 3, first: 7) == [0, 1, 2], "an item that is gone")
    }

    @Test func onlyWhatIsFilledInShows() throws {
        var list = SeriesList(name: "People", items: ["Ada", "Ben"])
        let age = try list.addProperty("Age"), eyes = try list.addProperty("Eye color")
        try list.setValue("34", of: age.id, for: "Ada")
        let facts = CategoryFacts.list(of: category("People", ["Ben", "Ada", "Cy"]), in: list, puzzleFrom: .now)
        #expect(facts.map(\.item) == ["Ben", "Ada", "Cy"], "in the puzzle's order")
        #expect(facts.map(\.values) == [[], [CategoryFacts.Value(name: "Age", value: "34")], []])
        #expect(eyes.name == "Eye color")
    }
}
