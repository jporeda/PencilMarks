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

    @Test func usualGridsFitAndTheLargestSlides() {
        for labels in WholeGridLabels.combinations {
            for width in [CGFloat(358), 370] {
                #expect(fits(layout(3, 3, labels, width: width), width))
                #expect(fits(layout(4, 5, labels, width: width), width))
                #expect(!fits(layout(6, 8, labels, width: width), width))
            }
        }
        #expect(layout(4, 5, [.titles, .names]).fontSize == 13)
    }

    @Test func everySquareCanBeTapped() {
        for labels in WholeGridLabels.combinations {
            for categories in BoardTest.categoryCounts {
                for items in BoardTest.itemCounts {
                    #expect(layout(categories, items, labels, width: 343).square >= LabeledGridLayout.leastSquare)
                }
            }
        }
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
                        let view = whole.grid.view(in: whole.most)
                        let comment: Comment = "\(definition.categories.count) at \(size), \(scale), \(labels)"
                        #expect(view.width >= whole.grid.square * 5, comment)
                        #expect(view.height >= whole.grid.row * 3, comment)
                    }
                }
            }
        }
        let request = PuzzleRoomRequest(definition: definitions[0], size: CGSize(width: 390, height: 719), hasIcons: true,
                                        textScale: 1, isLargestText: false)
        let room = BoardTest.room(definitions[0], request.size)
        let whole = BoardTest.whole(request, room, [.titles, .names])
        #expect(whole.grid.view(in: whole.most) == whole.grid.squares, "4 x 5 is wholly in view")
    }

    @Test func everyNameAndTitleHasRoom() {
        for names in [Self.long, Self.longest] {
            for (categories, items) in [(3, 3), (4, 5), (5, 5), (6, 8)] {
                for width in [CGFloat(343), 358, 370] {
                    for scale in [CGFloat(1), 1.5, 3.2] {
                        let layout = layout(categories, items, [.titles, .names], width: width, scale: scale, names: names)
                        let text = BoardFonts.measurer(size: layout.fontSize)
                        let comment: Comment = "\(categories)x\(items) at \(width), text \(scale)"
                        #expect(layout.fontSize >= 11, comment)
                        #expect(layout.square >= text.lineHeight, comment)
                        #expect(layout.band.side < width / 2 || fits(layout, width), comment)
                        for name in names.prefix(items) {
                            #expect(BoardTextFitting.singleLineWidth(of: name, text: text) <= layout.lean?.length ?? 0, comment)
                            #expect(BoardTextFitting.lineCount(of: name, width: layout.sideLean?.length ?? layout.band.side - 8, text: text) <= layout.sideLines, comment)
                            #expect(layout.row >= text.lineHeight * CGFloat(layout.sideLines) - 0.5, comment)
                        }
                        let title = BoardFonts.measurer(size: layout.titleSize)
                        #expect(BoardTextFitting.singleLineWidth(of: "Group 5", text: title) <= layout.part.width, comment)
                    }
                }
            }
        }
    }

    /// Names and Icons are in the empty corner where they fit, and under a grid that slides.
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
            #expect(whole(6, 8, labels).place == .panel(WholeGridPanel(width: 386, hasLabelsAtRight: false)))
            let large = whole(6, 8, labels), view = large.grid.view(in: large.most)
            #expect(large.most.width - large.grid.left - view.width < 6 && large.most.height - large.grid.head - view.height < 6,
                    "a grid that slides fills its room too")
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

    @Test func aTitleGoesBeforeItWouldBeCutOff() {
        func shows(_ index: Int, _ offset: CGFloat, _ room: CGFloat) -> Bool {
            LabeledGridLayout.showsTitle(at: index, part: 176, length: 40, offset: offset, room: room)
        }
        #expect(shows(0, 136, 352) && !shows(0, 146, 352))
        #expect(!shows(1, 0, 206), "at the far side too")
    }

    @Test func aSlideNeverEndsInTheEmptyCorner() {
        let layout = layout(6, 8, [.titles, .names])
        let part = layout.part, view = part
        let kept = CGPoint(x: part.width, y: part.height * 2)
        #expect(layout.offsetOnSections(kept, view: view) == kept)
        for x in stride(from: CGFloat(0), through: 5, by: 0.3) {
            for y in stride(from: CGFloat(0), through: 5, by: 0.3) {
                let offset = layout.offsetOnSections(CGPoint(x: part.width * x, y: part.height * y), view: view)
                #expect(offset.x >= 0 && offset.y >= 0 && offset.x / part.width + offset.y / part.height <= 4.01)
            }
        }
    }

    /// Where two sections are in view each way, at most one of the four places is empty.
    @Test func aSlideStopsEarlierWhereMoreIsInView() {
        let layout = layout(6, 8, .titles)
        let part = layout.part, view = CGSize(width: part.width * 2, height: part.height * 2)
        let end = layout.offsetOnSections(CGPoint(x: part.width * 2, y: part.height * 2), view: view)
        #expect(abs(end.x / part.width + end.y / part.height - 3) < 0.01)
    }

    /// One map at a time, in the empty place that shows most.
    @Test func theMapIsInTheEmptyPlaceMostInView() {
        let layout = layout(6, 8, .titles)
        let part = layout.part, view = CGSize(width: part.width * 1.9, height: part.height * 1.9)
        #expect(layout.mapRow(at: .zero, view: view) == nil, "nothing is empty at the first sections")
        #expect(layout.mapRow(at: CGPoint(x: part.width, y: part.height * 2), view: view) == 3)
        #expect(layout.mapRow(at: CGPoint(x: part.width * 1.3, y: part.height * 1.7), view: view) == 3)
        #expect(layout.mapRow(at: CGPoint(x: part.width * 1.7, y: part.height * 1.3), view: view) == 2)
        let offset = CGPoint(x: part.width * 1.3, y: part.height * 1.7), map = layout.mapFrame(at: offset, view: view)
        #expect(map.map { CGRect(origin: offset, size: view).insetBy(dx: -0.01, dy: -0.01).contains($0) } == true, "none of the map is cut off")
    }

    /// A tap on the map opens the section drawn there.
    @Test func theMapOpensTheSectionThatIsTapped() throws {
        let definition = BoardTest.definition(categories: 6, items: 8, names: nil)
        let boxes = StaircaseBoxes(definition: definition, filling: CGSize(width: 150, height: 200))
        for section in definition.blocks {
            let frame = try #require(boxes.frame(of: section))
            #expect(frame.size == CGSize(width: 30, height: 40))
            #expect(boxes.section(at: CGPoint(x: frame.midX, y: frame.midY)) == section)
        }
        #expect(boxes.section(at: CGPoint(x: 145, y: 195)) == nil, "its own empty corner")
    }

    @Test func aSlideEndsBetweenSquares() {
        let layout = layout(6, 8, [.titles, .icons])
        let place = layout.wholeSquares(CGPoint(x: layout.square * 2.4, y: layout.row * 3.6))
        #expect(abs(place.x - layout.square * 2) < 0.01 && abs(place.y - layout.row * 4) < 0.01)
    }

    /// Before sliding, no row or column is cut in half.
    @Test func onlyWholeSquaresAreInView() {
        for width in [CGFloat(343), 358, 370] {
            let room = CGSize(width: width, height: 401)
            let layout = layout(6, 8, [.titles, .names], width: width)
            let view = layout.view(in: room)
            #expect(view.width.isMultiple(of: layout.square))
            #expect(view.height.isMultiple(of: layout.row))
        }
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

    @Test func slidingBringsASectionIntoView() {
        let room = CGSize(width: 250, height: 300)
        let frame = CGRect(x: 408, y: 136, width: 136, height: 136)
        let offset = LabeledGridLayout.offset(revealing: frame, in: room, of: CGSize(width: 680, height: 680), from: .zero)
        #expect(offset == CGPoint(x: 294, y: 0))
        #expect(LabeledGridLayout.offset(revealing: frame, in: room, of: CGSize(width: 680, height: 680), from: offset) == offset)
        let back = LabeledGridLayout.offset(revealing: CGRect(x: 0, y: 0, width: 136, height: 136), in: room, of: CGSize(width: 680, height: 680),
                                            from: offset)
        #expect(back == .zero)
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
