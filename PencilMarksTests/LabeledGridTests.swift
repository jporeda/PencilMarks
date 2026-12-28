// Tests for the sizes of the whole grid, with and without names or icons at its edges.

import CoreGraphics
import Testing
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

    @Test func oneOrNeitherIsOn() {
        #expect(WholeGridLabels.none.tapping(.names) == .names)
        #expect(WholeGridLabels.names.tapping(.icons) == .icons)
        #expect(WholeGridLabels.icons.tapping(.names) == .names)
        #expect(WholeGridLabels.names.tapping(.names) == .none)
        #expect(WholeGridLabels.icons.tapping(.icons) == .none)
        #expect(WholeGridLabels(rawValue: "both") == nil)
    }

    @Test func usualGridsFitAndTheLargestSlides() {
        for labels in [WholeGridLabels.none, .names, .icons] {
            for width in [CGFloat(358), 370] {
                #expect(fits(layout(3, 3, labels, width: width), width))
                #expect(fits(layout(4, 5, labels, width: width), width))
                #expect(!fits(layout(6, 8, labels, width: width), width))
            }
        }
        #expect(layout(4, 5, .names).fontSize == 13)
    }

    @Test func everySquareCanBeTapped() {
        for labels in [WholeGridLabels.none, .names, .icons] {
            for categories in 3...6 {
                for items in 3...8 {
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
                    for labels in [WholeGridLabels.none, .names, .icons] {
                        let room = BoardTest.room(definition, size, scale: scale, isLargest: isLargest)
                        let request = PuzzleRoomRequest(definition: definition, size: size, hasIcons: true,
                                                        textScale: scale, isLargestText: isLargest)
                        let whole = WholeGridRoom(request: request, room: room, labels: labels)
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
        let whole = WholeGridRoom(request: request, room: room, labels: .names)
        #expect(whole.grid.view(in: whole.most) == whole.grid.squares, "4 x 5 is wholly in view")
    }

    @Test func everyNameAndTitleHasRoom() {
        for names in [Self.long, Self.longest] {
            for (categories, items) in [(3, 3), (4, 5), (5, 5), (6, 8)] {
                for width in [CGFloat(343), 358, 370] {
                    for scale in [CGFloat(1), 1.5, 3.2] {
                        let layout = layout(categories, items, .names, width: width, scale: scale, names: names)
                        let text = BoardFonts.measurer(size: layout.fontSize)
                        let comment: Comment = "\(categories)x\(items) at \(width), text \(scale)"
                        #expect(layout.fontSize >= 11, comment)
                        #expect(layout.square >= text.lineHeight, comment)
                        #expect(layout.band.side < width / 2 || fits(layout, width), comment)
                        for name in names.prefix(items) {
                            #expect(BoardTextFitting.singleLineWidth(of: name, text: text) + 8 <= min(layout.band.side, layout.band.top), comment)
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
            return WholeGridRoom(request: request,
                                 room: BoardTest.room(definition, size, scale: scale, isLargest: isLargest), labels: labels)
        }
        for labels in [WholeGridLabels.none, .names, .icons] {
            guard case let .panel(button) = whole(6, 8, labels).place else {
                Issue.record("\(whole(6, 8, labels).place)")
                continue
            }
            #expect(button >= 60)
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

    /// At the usual text size every button is in the corner, clear of the sections.
    @Test func theCornerHoldsEveryButtonOfTheWholeGrid() throws {
        for (categories, items) in [(3, 4), (3, 6), (3, 8), (4, 3), (4, 4), (4, 5), (4, 6), (5, 4), (5, 5)] {
            for width in [CGFloat(375), 390, 402, 440] {
                for (labels, names) in [(WholeGridLabels.none, nil), (.names, nil), (.icons, nil), (.names, Self.long), (.names, Self.longest)] {
                    let definition = BoardTest.definition(categories: categories, items: items, names: names)
                    let size = CGSize(width: width, height: width * 1.82)
                    let request = PuzzleRoomRequest(definition: definition, size: size, hasIcons: true, textScale: 1,
                                                    isLargestText: false)
                    let whole = WholeGridRoom(request: request, room: BoardTest.room(definition, size), labels: labels)
                    let comment: Comment = "\(categories)x\(items), \(width) wide, \(labels) \(names?.first ?? "")"
                    let isWhole = whole.grid.view(in: whole.most) == whole.grid.squares
                    guard case let .all(corner) = whole.place else {
                        if !isWhole, names != nil { continue }
                        Issue.record("not in the corner: \(comment), sections of \(whole.grid.part)")
                        continue
                    }
                    #expect(corner.side >= 41, comment)
                    #expect(corner.hasArrows == (categories > 3) || names != nil, comment)
                    #expect(Set(corner.slots.map(\.control)).count == (corner.hasArrows ? 8 : 9), comment)
                    let part = whole.grid.part, columns = whole.grid.columns
                    let beside = max(0, (whole.most.width - whole.grid.left - whole.grid.squares.width) / 2)
                    let least = corner.size(of: .bottomRight)
                    var corners = corner.slots.filter { $0.corner == .bottomRight }.map { slot -> CGPoint in
                        let middle = corner.middle(of: slot)
                        return CGPoint(x: least.width - middle.x + corner.side / 2,
                                       y: least.height - middle.y + corner.side / 2)
                    }
                    let first = corner.size(of: .topLeft)
                    #expect(first.width <= max(0, whole.grid.left - 3) && first.height <= max(0, whole.grid.head - 3), comment)
                    let free = whole.most.height - whole.grid.head - whole.grid.squares.height
                    #expect(free >= -0.5 && (free < CGFloat(items * columns) / 3 + 1 || whole.grid.row >= whole.grid.square * 2.4), "fills the height: \(free), \(comment)")
                    if corner.hasArrows { corners.append(CGPoint(x: corner.arrows, y: corner.arrows)) }
                    for point in corners {
                        // How far up and left of the grid's bottom right the sections start there.
                        let band = Int(((point.y + 2) / part.height).rounded(.up))
                        #expect(point.x <= part.width * CGFloat(columns - band) + beside - 2, comment)
                    }
                }
            }
        }
    }

    /// Where Names and Icons are, from the grid's bottom right, whichever of them is on.
    @Test func namesAndIconsStayWhereTheyAreWhenTapped() {
        for (categories, items) in [(3, 4), (3, 6), (4, 4), (4, 5), (4, 6), (5, 4), (5, 5)] {
            for width in [CGFloat(375), 390, 402, 440] {
                for names in [nil, Self.long] {
                    let definition = BoardTest.definition(categories: categories, items: items, names: names)
                    let size = CGSize(width: width, height: width * 1.82)
                    let request = PuzzleRoomRequest(definition: definition, size: size, hasIcons: true, textScale: 1, isLargestText: false)
                    let room = BoardTest.room(definition, size)
                    let places = WholeGridLabels.allCases.compactMap { labels -> [CGPoint]? in
                        guard case let .all(corner) = WholeGridRoom(request: request, room: room, labels: labels).place else { return nil }
                        let box = corner.size(of: .bottomRight)
                        return [WholeGridCorner.Control.names, .icons].compactMap { control in
                            corner.slots.first { $0.control == control && $0.corner == .bottomRight }.map {
                                let middle = corner.middle(of: $0)
                                return CGPoint(x: box.width - middle.x, y: box.height - middle.y)
                            }
                        }
                    }
                    // The clue box gets what the grid leaves, so it is as high with each of them.
                    let heights = WholeGridLabels.allCases.map { WholeGridRoom(request: request, room: room, labels: $0) }
                        .filter { if case .all = $0.place { true } else { false } }
                        .map(\.most.height)
                    #expect(heights.allSatisfy { abs($0 - heights[0]) < 0.5 }, "\(categories)x\(items), \(width) wide: \(heights)")
                    // Icons take little room: where no button is at the top left, they move none.
                    let still = [WholeGridLabels.none, .icons].compactMap { labels -> WholeGridCorner? in
                        guard case let .all(corner) = WholeGridRoom(request: request, room: room, labels: labels).place,
                              corner.size(of: .topLeft) == .zero else { return nil }
                        return corner
                    }
                    #expect(still.allSatisfy { $0 == still[0] }, "\(categories)x\(items), \(width) wide: Icons moves a button")
                    if names == nil {
                        let corners = WholeGridLabels.allCases.map { WholeGridRoom(request: request, room: room, labels: $0).place }
                        #expect(corners.allSatisfy { $0 == corners[0] }, "with short names no button moves")
                    }
                    #expect(places.allSatisfy { $0.count == 2 && $0 == places[0] },
                            "\(categories)x\(items), \(width) wide, \(names?.first ?? "")")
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
        let layout = layout(6, 8, .names)
        let part = layout.part
        let kept = CGPoint(x: part.width, y: part.height * 2)
        #expect(layout.offsetOnSections(kept) == kept)
        for x in stride(from: CGFloat(0), through: 5, by: 0.3) {
            for y in stride(from: CGFloat(0), through: 5, by: 0.3) {
                let offset = layout.offsetOnSections(CGPoint(x: part.width * x, y: part.height * y))
                #expect(offset.x >= 0 && offset.y >= 0 && offset.x / part.width + offset.y / part.height <= 4.01)
            }
        }
    }

    /// Before sliding, no row or column is cut in half.
    @Test func onlyWholeSquaresAreInView() {
        for width in [CGFloat(343), 358, 370] {
            let room = CGSize(width: width, height: 401)
            let layout = layout(6, 8, .names, width: width)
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
        let layout = LabeledGridLayout(definition: definition, labels: .names, page: CGSize(width: 370, height: 450),
                                       textScale: 1)
        #expect(layout.band.top < layout.band.side / 2)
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
