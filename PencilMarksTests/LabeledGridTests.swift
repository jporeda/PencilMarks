// Tests for the sizes of the whole grid, with and without names or icons at its edges.

import CoreGraphics
import Foundation
import Testing
import UIKit
@testable import PencilMarks

@MainActor
struct LabeledGridTests {
    private static let long = ["Conservatory", "Ben", "Cy", "Dot", "Eve", "Fay", "Gus", "Hal"]
    /// Names of 20 characters.
    private static let longest = ["Wendy Marlborough-Wu", "Ben", "Cy", "Dot", "Eve", "Fay", "Gus", "Hal"]

    private func layout(_ categories: Int, _ items: Int, _ labels: WholeGridLabels, width: CGFloat = 370,
                        scale: CGFloat = 1, names: [String] = long) -> LabeledGridLayout {
        LabeledGridLayout(definition: BoardTest.definition(categories: categories, items: items, names: names),
                          labels: labels, page: CGSize(width: width, height: 450), textScale: scale)
    }

    private func fits(_ layout: LabeledGridLayout, _ width: CGFloat = 370) -> Bool {
        layout.left + layout.squares.width <= width
    }

    @Test func eachOfTheThreeIsOnOrOffByItself() {
        var labels: WholeGridLabels = .titles
        for (tapped, then) in [(WholeGridLabels.names, WholeGridLabels([.titles, .names])), (.icons, [.titles, .names, .icons]),
                               (.titles, [.names, .icons]), (.names, .icons), (.icons, [])] {
            labels.formSymmetricDifference(tapped)
            #expect(labels == then)
        }
        #expect(WholeGridLabels.each.map(\.word) == ["Titles", "Icons", "Names"])
        #expect(Set(WholeGridLabels.combinations).count == 8)
    }

    /// What an earlier version stored goes on, and that version still finds it.
    @Test func whatWasChosenBeforeStillShows() throws {
        let name = "WholeGridLabels.tests", defaults = try #require(UserDefaults(suiteName: name))
        defer { defaults.removePersistentDomain(forName: name) }
        #expect(WholeGridLabels.atFirst(in: defaults) == .titles)
        for (word, labels) in [("none", WholeGridLabels.titles), ("icons", [.titles, .icons]), ("names", [.titles, .names]), ("other", .titles)] {
            defaults.set(word, forKey: SavedSetting.earlierWholeGridShows)
            #expect(WholeGridLabels.atFirst(in: defaults) == labels)
        }
        #expect(SavedSetting.wholeGridShows != SavedSetting.earlierWholeGridShows, "a number there would mean nothing to the earlier version")
        #expect(WholeGridLabels(rawValue: 12) == .names, "what a later version adds is left out")
    }

    /// Every puzzle is all in view, whatever is beside it.
    @Test func everyGridFitsItsRoom() {
        for labels in WholeGridLabels.combinations {
            for (categories, items) in [(3, 3), (3, 8), (4, 5), (5, 5), (5, 8), (6, 3), (6, 6), (6, 8)] {
                for width in [CGFloat(343), 358, 370, 424] {
                    for names in [Self.long, Self.longest] {
                        let layout = layout(categories, items, labels, width: width, names: names), comment: Comment = "\(categories)x\(items), \(labels.rawValue), \(width)"
                        #expect(fits(layout, width) && layout.head + layout.squares.height <= 450.01, comment)
                        // Smaller squares are for puzzles too large for others, and never so small that they can't be seen.
                        // No phone leaves the grid less than 359 pt.
                        let least: CGFloat = width < 350 ? 4 : items * (categories - 1) <= 15 && names == Self.long ? LabeledGridLayout.leastSquare : 5
                        #expect(layout.square >= least && layout.row >= 5, "\(comment): \(layout.square) x \(layout.row)")
                    }
                }
            }
        }
        #expect(layout(4, 5, [.titles, .names]).fontSize == 13)
    }

    /// The controls are the same as with one section, and the grid keeps a useful height.
    @Test func theWholeGridHasRoomOnEveryPhone() {
        let definitions = [BoardTest.definition(categories: 4, items: 5, names: Self.long),
                           BoardTest.definition(categories: 6, items: 8, names: Self.longest)]
        for definition in definitions {
            for size in [CGSize(width: 375, height: 640), CGSize(width: 390, height: 719), CGSize(width: 402, height: 734)] {
                for (scale, isLargest) in [(CGFloat(1), false), (1.35, false), (3.2, true)] {
                    for labels in WholeGridLabels.combinations {
                        let room = BoardTest.room(definition, size, scale: scale, isLargest: isLargest)
                        let request = PuzzleRoomRequest(definition: definition, size: size, hasIcons: true,
                                                        textScale: scale, isLargestText: isLargest)
                        let whole = BoardTest.whole(request, room, labels)
                        let comment: Comment = "\(definition.categories.count) at \(size), \(scale), \(labels)"
                        #expect(whole.grid.left + whole.grid.squares.width <= whole.most.width + 0.01, comment)
                        #expect(whole.grid.head + whole.grid.squares.height <= whole.most.height + 0.01, comment)
                    }
                }
            }
        }
    }

    @Test func everyNameAndTitleHasRoom() {
        for names in [Self.long, Self.longest] {
            for (categories, items) in [(3, 3), (4, 5), (5, 5), (6, 8)] {
                for width in [CGFloat(343), 358, 370] {
                    for scale in [CGFloat(1), 1.5, 3.2] {
                        let layout = layout(categories, items, [.titles, .names], width: width, scale: scale, names: names)
                        let text = BoardFonts.measurer(size: layout.fontSize), top = BoardFonts.measurer(size: layout.headSize)
                        let comment: Comment = "\(categories)x\(items) at \(width), text \(scale)"
                        // Smaller letters are only for squares too small for others.
                        #expect(layout.fontSize >= (names == Self.long && scale == 1 && layout.square >= 14 ? 11 : 7) && fits(layout, width), comment)
                        for name in names.prefix(items) {
                            #expect(BoardTextFitting.singleLineWidth(of: name, text: top) <= layout.lean?.length ?? 0, comment)
                            #expect(BoardTextFitting.lineCount(of: name, width: layout.sideLean?.length ?? layout.band.side - 8, text: text) <= layout.sideLines, comment)
                            // The letters of names that lean are clear of each other also where a row is a little lower than a line.
                            let letters = BoardFonts.lean(size: layout.fontSize)
                            #expect(layout.row >= (layout.sideLean == nil || layout.sideLines > 1 ? text.lineHeight * CGFloat(layout.sideLines) - 0.5 : letters.above + letters.below + 1), comment)
                        }
                        let title = BoardFonts.measurer(size: layout.titleSize)
                        #expect(BoardTextFitting.minimalWidth(for: ["Group 5"], lines: layout.titleLines, text: title) <= layout.part.width, comment)
                    }
                }
            }
        }
    }

    /// The buttons are in the empty corner, also of the largest puzzle.
    @Test func theButtonsNeverCoverSquares() {
        func whole(_ categories: Int, _ items: Int, _ labels: WholeGridLabels, scale: CGFloat = 1,
                   isLargest: Bool = false) -> WholeGridRoom {
            let definition = BoardTest.definition(categories: categories, items: items, names: Self.long)
            let size = CGSize(width: 402, height: 734)
            let request = PuzzleRoomRequest(definition: definition, size: size, hasIcons: true, textScale: scale,
                                            isLargestText: isLargest)
            return BoardTest.whole(request, BoardTest.room(definition, size, scale: scale, isLargest: isLargest), labels)
        }
        for labels in WholeGridLabels.combinations {
            let large = whole(6, 8, labels)
            if case .all = large.place {} else { Issue.record("not in the corner: \(labels)") }
            #expect(large.most.width - large.grid.left - large.grid.squares.width < 14, "a large grid fills its room too")
            #expect(whole(4, 5, labels, scale: 3.2, isLargest: true).place == .row)
            for (categories, items) in [(3, 4), (4, 3), (4, 5), (5, 5), (5, 6)] {
                let room = whole(categories, items, labels), larger = whole(categories, items, labels, scale: 1.35)
                #expect(room.button.height >= 44 && larger.button.height >= 44)
                for room in [room, larger] where room.place == .corner || room.place == .stackedCorner {
                    let isStacked = room.place == .stackedCorner
                    let height = isStacked ? room.button.height * 2 : room.button.height
                    let width = isStacked ? room.button.width : room.button.width * 2
                    #expect(height < room.grid.part.height)
                    #expect(width < room.grid.part.width * CGFloat(room.grid.columns - 1))
                }
            }
        }
    }

    @Test func aTitleStaysWithTheVisiblePartOfItsSection() {
        func middle(_ offset: CGFloat) -> CGFloat {
            LabeledGridLayout.titleMiddle(at: 0, part: 176, length: 40, offset: offset, room: 352)
        }
        #expect(middle(0) == 88, "wholly in view: in the middle")
        #expect(middle(88) == 44, "half slid off: in the middle of what is left")
        #expect(middle(166) == -10, "nearly gone: it leaves with its section")
    }

    /// Short names across the top don't get the room of a long one at the side.
    @Test func eachEdgeHasTheRoomItsOwnNamesNeed() {
        let definition = GridDefinition(categories: [
            PuzzleCategory(name: "People", items: ["Alexandra Montgomery", "Ben", "Cy"]),
            PuzzleCategory(name: "Rooms", items: ["Hall", "Attic", "Cellar"]),
            PuzzleCategory(name: "Cakes", items: ["Plum", "Lemon", "Cherry"])
        ])
        let layout = LabeledGridLayout(definition: definition, labels: [.titles, .names], page: CGSize(width: 370, height: 450),
                                       textScale: 1)
        #expect(layout.band.top < layout.band.side)
    }

    /// A long name at the side takes two lines rather than the squares' room.
    @Test func aLongNameAtTheSideWraps() {
        let definition = GridDefinition(categories: [
            PuzzleCategory(name: "People", items: ["Alexandra Montgomery", "Ben", "Cy", "Dot", "Eve"]),
            PuzzleCategory(name: "Rooms", items: ["Hall", "Attic", "Cellar", "Kitchen", "Library"]),
            PuzzleCategory(name: "Cakes", items: ["Plum", "Lemon", "Cherry", "Walnut", "Ginger"]),
            PuzzleCategory(name: "Things", items: ["Lantern", "Rope", "Book", "Key", "Vase"])
        ])
        for (width, height) in [(CGFloat(374), CGFloat(560)), (386, 570)] {
            let layout = LabeledGridLayout(definition: definition, labels: [.titles, .names], page: CGSize(width: width, height: height), textScale: 1)
            #expect(layout.sideLines == 2 && layout.square >= 16.5, "\(layout.square) at \(width)")
        }
        let low = LabeledGridLayout(definition: definition, labels: [.titles, .names], page: CGSize(width: 374, height: 400), textScale: 1)
        #expect(low.sideLines == 1, "two lines need higher rows")
    }

    /// Every button's word has the same size, and room.
    @Test func theWordsOfTheButtonsAreOneSize() {
        let controls = WholeGridCorner.Control.allCases
        let mixed = SmallWords(buttons: controls.enumerated().map { ($1, $0 < 4 ? 110 : 58) })
        #expect(mixed == SmallWords(buttons: controls.map { ($0, 58) }), "the narrowest decides")
        #expect(mixed.size >= 10)
        #expect(SmallWords(buttons: controls.map { ($0, 120) }).size == SmallWords.usual)
        for width in stride(from: CGFloat(41), through: 120, by: 1) {
            let words = SmallWords(buttons: controls.map { ($0, width) })
            let font = UIFont.systemFont(ofSize: words.size, weight: .semibold, width: words.isNarrow ? .condensed : .standard)
            #expect(("Everything" as NSString).size(withAttributes: [.font: font]).width <= width - 2, "\(width)")
        }
    }

    @Test func iconsThatLookTheSameGetTwoLetters() {
        let definition = GridDefinition(categories: [
            PuzzleCategory(name: "People", items: ["Ada", "Alexandra Montgomery", "Adam", "Ben"]),
            PuzzleCategory(name: "Rooms", items: ["Hall", "Attic", "Cellar", "Garden"])
        ])
        var icons: [ItemRef: ItemIcon] = [:]
        for item in 0..<4 {
            icons[ItemRef(category: 0, item: item)] = ItemIcon(symbol: ItemIcon.letterSymbol, color: .red)
            icons[ItemRef(category: 1, item: item)] = ItemIcon(symbol: item < 3 ? "door.left.hand.closed" : "leaf.fill", color: .blue)
        }
        icons[ItemRef(category: 1, item: 2)]?.picture = Data([1])
        let pairs = IconLetters.pairs(for: definition, icons: icons)
        #expect((0..<4).map { pairs[ItemRef(category: 0, item: $0)] } == ["Ad", "AM", "Aa", nil])
        #expect((0..<4).map { pairs[ItemRef(category: 1, item: $0)] } == ["Ha", "At", nil, nil], "a drawing and a symbol of its own stay")
    }

    @Test func namesWithNumbersShowTheirNumber() {
        let categories = [PuzzleCategory(name: "Times", items: ["10 am", "9 am", "9 pm", "11 am"]),
                          PuzzleCategory(name: "Scores", items: ["35 points", "30 points", "40 points", "3:30"])]
        let definition = GridDefinition(categories: categories)
        var icons: [ItemRef: ItemIcon] = [:]
        for category in 0..<2 { for item in 0..<4 { icons[ItemRef(category: category, item: item)] = ItemIcon(symbol: "clock", color: .red) } }
        let pairs = IconLetters.pairs(for: definition, icons: icons)
        #expect((0..<4).map { pairs[ItemRef(category: 0, item: $0)] } == ["10", "9A", "9P", "11"])
        #expect((0..<3).map { pairs[ItemRef(category: 1, item: $0)] } == ["35", "30", "40"])
        #expect(pairs[ItemRef(category: 1, item: 3)] != "3", "half past three is not three")
    }

    @Test func everyNameGetsAnIconAndTheSeriesOnesStay() {
        let definition = GridDefinition(categories: [
            PuzzleCategory(name: "People", items: ["Ada", "Abe", "Ann"]),
            PuzzleCategory(name: "Rooms", items: ["Hall", "Attic", "Cellar"])
        ])
        let known = ItemIcon.suggested(for: "Hall")
        let icons = LetterColors.icons(for: definition, known: [ItemRef(category: 1, item: 0): known])
        #expect(icons.count == 6)
        #expect(icons[ItemRef(category: 1, item: 0)] == known)
        let people = (0..<3).compactMap { icons[ItemRef(category: 0, item: $0)] }.filter(\.isLetter)
        #expect(Set(people.map(\.color)).count == people.count, "equal letters differ in color")
    }
}

private extension CGFloat {
    func isMultiple(of length: CGFloat) -> Bool {
        let count = self / length
        return abs(count - count.rounded()) < 0.01
    }
}
