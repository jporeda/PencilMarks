// Tests for where the whole grid's buttons are: in the corner it leaves
// empty, or under it, for every size a puzzle can have.

import CoreGraphics
@testable import PencilMarks
import Testing
import UIKit

@MainActor
struct WholeGridButtonsTests {
    typealias Slot = WholeGridCorner.Slot

    /// Names no longer than most, one of 12 letters, and one or all of 20.
    private static let names: [[String]?] = [
        nil, ["Conservatory", "Ben", "Cy", "Dot", "Eve", "Fay", "Gus", "Hal", "Ida", "Jo"],
        ["Wendy Marlborough-Wu", "Ben", "Cy", "Dot", "Eve", "Fay", "Gus", "Hal", "Ida", "Jo"], BoardTest.longNames
    ]
    private static let widths: [CGFloat] = [375, 390, 402, 440]

    @MainActor private struct Puzzle {
        let definition: GridDefinition
        let size: CGSize
        let comment: Comment
        let rooms: [(labels: WholeGridLabels, room: WholeGridRoom)]

        init(_ categories: Int, _ items: Int, width: CGFloat, names: [String]?) {
            definition = BoardTest.definition(categories: categories, items: items, names: names)
            size = CGSize(width: width, height: width * 1.82)
            comment = "\(categories)x\(items), \(width) wide, \(names?.last ?? "short")"
            let request = PuzzleRoomRequest(definition: definition, size: size, hasIcons: true, textScale: 1, isLargestText: false)
            let room = BoardTest.room(definition, size)
            rooms = WholeGridLabels.allCases.map { ($0, WholeGridRoom(request: request, room: room, labels: $0)) }
        }
    }

    /// Every size a puzzle can have, on every width of phone, with every length of names.
    /// Worked out once for all the tests, as it takes a while.
    private static let puzzles: [Puzzle] = BoardTest.categoryCounts.flatMap { categories in
        BoardTest.itemCounts.flatMap { items in
            widths.flatMap { width in names.map { Puzzle(categories, items, width: width, names: $0) } }
        }
    }

    private static func everyPuzzle(_ check: (Puzzle) -> Void) { puzzles.forEach(check) }

    private static func placed(_ room: WholeGridRoom) -> (slots: [Slot], size: CGSize)? {
        switch room.place {
        case let .all(corner): (corner.slots, corner.size)
        case let .panel(panel): (panel.slots, panel.size)
        default: nil
        }
    }

    /// A button's place counted from the bottom right of the screen's column, which stays where it is.
    private static func fromBottomRight(_ control: WholeGridCorner.Control, in room: WholeGridRoom) -> CGRect? {
        placed(room).flatMap { placed in
            placed.slots.first { $0.control == control }?.frame.offsetBy(dx: -placed.size.width, dy: -placed.size.height)
        }
    }

    /// The place at the bottom right stays under the finger while the names change the size of the grid.
    @Test func theBottomRightStaysWithAllThreeLabels() {
        Self.everyPuzzle { puzzle in
            let frames = puzzle.rooms.compactMap { Self.fromBottomRight(.labels, in: $0.room) }
            #expect(frames.count == 3, puzzle.comment)
            for one in frames { for other in frames {
                #expect(one.insetBy(dx: 1, dy: 1).contains(CGPoint(x: other.midX, y: other.midY)), "\(frames), \(puzzle.comment)")
            } }
        }
    }

    /// The bottom of the grid is where it was too, so that the buttons in its corner are.
    @Test func theRoomOfTheGridDoesNotDependOnTheLabels() {
        Self.everyPuzzle { puzzle in
            let heights = puzzle.rooms.map(\.room).filter { if case .all = $0.place { true } else { false } }.map(\.most.height)
            #expect(heights.allSatisfy { abs($0 - (heights.first ?? 0)) < 0.5 }, "\(heights), \(puzzle.comment)")
        }
    }

    @Test func everyButtonIsThereOnceAndZoomIsTheLargest() throws {
        Self.everyPuzzle { puzzle in
            for (labels, room) in puzzle.rooms {
                guard let (slots, size) = Self.placed(room) else {
                    Issue.record("no place for the buttons, \(puzzle.comment)")
                    continue
                }
                let comment: Comment = "\(labels), \(puzzle.comment)"
                #expect(Set(slots.map(\.control)) == Set(WholeGridCorner.Control.allCases) && slots.count == 10, comment)
                func area(_ slot: Slot) -> CGFloat { slot.frame.width * slot.frame.height }
                let zoom = slots.first { $0.control == .zoom }.map(area) ?? 0
                #expect(slots.allSatisfy { $0.control == .zoom || area($0) * 1.4 < zoom }, "\(slots.map(\.frame)), \(comment)")
                for (index, slot) in slots.enumerated() {
                    #expect(CGRect(origin: .zero, size: size).insetBy(dx: -0.5, dy: -0.5).contains(slot.frame), comment)
                    #expect(!slots.dropFirst(index + 1).contains { $0.frame.insetBy(dx: 1, dy: 1).intersects(slot.frame) }, comment)
                }
                let undo = slots.first { $0.control == .undo }?.frame ?? .null, tool = slots.first { $0.control == .tool }?.frame ?? .null
                #expect(WholeGridCorner.touches(undo, tool), "Undo isn't beside what taps do, \(comment)")
            }
        }
    }

    /// A finger's size with usual names. Long ones leave less, as the grid comes first.
    @Test func theButtonsAreLargeEnough() {
        Self.everyPuzzle { puzzle in
            for (labels, room) in puzzle.rooms {
                let sides = Self.placed(room)?.slots.map { min($0.frame.width, $0.frame.height) } ?? []
                let isUsual = puzzle.definition.categories[0].items.allSatisfy { $0.count <= 3 }
                #expect((sides.min() ?? 0) >= (isUsual ? 42.5 : 30), "\(sides.min() ?? 0), \(labels), \(puzzle.comment)")
            }
        }
    }

    /// The buttons take nothing from the grid: beside it, they are clear of every section.
    @Test func theCornersButtonsAreOnNoSection() {
        Self.everyPuzzle { puzzle in
            for (labels, room) in puzzle.rooms {
                guard case let .all(corner) = room.place else { continue }
                let part = room.grid.part, comment: Comment = "\(labels), \(puzzle.comment)"
                let free = room.most.height - room.grid.head - room.grid.squares.height
                #expect(free >= -0.5 && free < CGFloat(puzzle.definition.itemCount * room.grid.columns) / 3 + 1, "fills the height: \(free), \(comment)")
                for step in 0..<room.grid.columns - 1 {
                    let left = corner.size.width - part.width * CGFloat(step + 1)
                    for frame in corner.slots.map(\.frame) where frame.minY < part.height * CGFloat(step + 1) - 5 && frame.maxY > part.height * CGFloat(step) {
                        #expect(frame.minX >= left - 0.5, "on a section: \(comment)")
                    }
                }
            }
        }
    }

    /// The buttons go under the grid only where it slides.
    @Test func aGridInViewHasItsButtonsInTheCorner() {
        Self.everyPuzzle { puzzle in
            for (labels, room) in puzzle.rooms where room.grid.view(in: room.most) == room.grid.squares {
                guard case .all = room.place else {
                    // The names of 20 letters can leave sections too small for buttons.
                    if puzzle.definition.categories[0].items.contains(where: { $0.count > 12 }) { continue }
                    Issue.record("under the grid: \(labels), \(puzzle.comment)")
                    continue
                }
            }
        }
    }

    /// The approved places, on a phone of 390 points.
    @Test func theApprovedPuzzlesHaveTheirButtonsInPlace() throws {
        let manor = Puzzle(4, 5, width: 390, names: nil).rooms[0].room
        guard case let .all(corner) = manor.place else { Issue.record("not in the corner"); return }
        func frame(_ control: WholeGridCorner.Control) throws -> CGRect { try #require(corner.slots.first { $0.control == control }).frame }
        let zoom = try frame(.zoom)
        #expect(abs(zoom.width - 155) < 3 && abs(zoom.height - 122) < 8, "\(zoom.size)")
        let rows: [[WholeGridCorner.Control]] = [[.clues, .matches], [.notes, .category], [.highlight, .zoom], [.undo, .tool, .labels]]
        for row in rows { for (one, next) in zip(row, row.dropFirst()) { #expect(try frame(one).maxX < frame(next).minX) } }
        for (over, under) in [(WholeGridCorner.Control.clues, WholeGridCorner.Control.notes), (.notes, .highlight), (.highlight, .crossOut),
                              (.crossOut, .undo), (.zoom, .labels)] {
            #expect(try frame(over).maxY < frame(under).minY, "\(over) over \(under)")
        }

        let panel = WholeGridPanel(width: 374, hasLabelsAtRight: false)
        #expect(panel.slots[0] == Slot(control: .zoom, frame: CGRect(x: 283, y: 0, width: 91, height: 91)))
        #expect(panel.slots.dropFirst().map(\.control) == [.clues, .matches, .notes, .category, .highlight, .labels, .crossOut, .undo, .tool])
    }

    /// It is worked out when the labels change, so nobody may notice it.
    @Test func theCornerIsWorkedOutQuickly() {
        let rooms = [CGSize(width: 71, height: 110), CGSize(width: 66, height: 105), CGSize(width: 60, height: 100)]
            .map { WholeGridCorner.Room(part: $0, columns: 5) }
        #expect(WholeGridCorner(room: rooms[0], others: Array(rooms.dropFirst()), textScale: 1) != nil)
        // The best of several, as other work on the computer only ever adds time.
        let time = (0..<5).map { _ in
            ContinuousClock().measure { _ = WholeGridCorner(room: rooms[0], others: Array(rooms.dropFirst()), textScale: 1) }
        }.min() ?? .zero
        #expect(time < .milliseconds(100), "\(time)")
    }

    // MARK: What is in the places

    /// The places stay as they were arranged for ten buttons, and only the choice of labels grows beyond its own.
    @Test func theButtonsChangePlacesWithoutMovingAny() {
        let held = Dictionary(uniqueKeysWithValues: WholeGridCorner.Control.allCases.map { ($0, $0.held) })
        #expect(held == [.clues: .tool, .tool: .clues, .matches: .undo, .undo: .matches, .labels: .notes, .notes: .highlight,
                         .highlight: .labels, .zoom: .zoom, .category: nil, .crossOut: nil])
        Self.everyPuzzle { puzzle in
            for (_, room) in puzzle.rooms {
                guard let (slots, _) = Self.placed(room) else { continue }
                let shown = Dictionary(uniqueKeysWithValues: WholeGridCorner.buttons(in: slots).map { ($0.control, $0.frame) })
                #expect(shown.count == 8, puzzle.comment)
                for place in slots {
                    guard let control = place.control.held, control != .labels else { continue }
                    #expect(shown[control] == place.frame, "\(control), \(puzzle.comment)")
                }
            }
        }
    }

    /// The places the choice of labels fills: all that lie whole in it.
    private static func filled(_ slots: [Slot]) -> Set<WholeGridCorner.Control> {
        let frame = WholeGridCorner.buttons(in: slots).first { $0.control == .labels }?.frame ?? .null
        return Set(slots.filter { frame.insetBy(dx: -0.5, dy: -0.5).contains($0.frame) }.map(\.control))
    }

    /// It fills whole empty places only, the same ones with all labels in the same arrangement, and covers no other button.
    @Test func theChoiceOfLabelsFillsTheEmptyPlacesBesideIt() {
        Self.everyPuzzle { puzzle in
            // The buttons in the corner have one arrangement with all labels, and those under the grid another.
            var arrangements: [Bool: Set<Set<WholeGridCorner.Control>>] = [:]
            var stacked: [Bool: Set<Bool>] = [:]
            for (labels, room) in puzzle.rooms {
                guard let (slots, _) = Self.placed(room) else { continue }
                let comment: Comment = "\(labels), \(puzzle.comment)"
                let buttons = WholeGridCorner.buttons(in: slots), filled = Self.filled(slots)
                let frame = buttons.first { $0.control == .labels }?.frame ?? .null
                #expect(filled.contains(.highlight) && filled.isSubset(of: [.highlight, .category, .crossOut]), comment)
                let area = slots.filter { filled.contains($0.control) }.reduce(0) { $0 + $1.frame.width * $1.frame.height }
                #expect(area > frame.width * frame.height * 0.9, "more than its places and the gaps, \(comment)")
                #expect(!buttons.contains { $0.control != .labels && $0.frame.insetBy(dx: 1, dy: 1).intersects(frame) }, comment)
                let cut = WholeGridLabelsSelect.Cut(frame.size)
                let isInCorner = if case .all = room.place { true } else { false }
                arrangements[isInCorner, default: []].insert(filled)
                stacked[isInCorner, default: []].insert(cut.isStacked)
                // Its words are whole.
                let font = UIFont.systemFont(ofSize: cut.words.size, weight: .semibold, width: cut.words.isNarrow ? .condensed : .standard)
                for word in WholeGridLabels.round.map(\.word) where !cut.words.isSymbolsOnly {
                    let size = (word as NSString).size(withAttributes: [.font: font])
                    #expect(size.width <= cut.segment.width - 8 && size.height <= cut.segment.height, "\(word), \(comment)")
                }
            }
            #expect(arrangements.values.allSatisfy { $0.count == 1 } && stacked.values.allSatisfy { $0.count == 1 },
                    "\(arrangements), \(stacked), \(puzzle.comment)")
        }
    }

    @Test func onlyWholePlacesThatTouchAreJoined() {
        let place = CGRect(x: 0, y: 0, width: 50, height: 40)
        let right = CGRect(x: 53, y: 0, width: 60, height: 40), under = CGRect(x: 0, y: 43, width: 50, height: 90)
        #expect(WholeGridCorner.grown(place, over: []) == place)
        #expect(WholeGridCorner.grown(place, over: [right]) == CGRect(x: 0, y: 0, width: 113, height: 40))
        #expect(WholeGridCorner.grown(place, over: [right, under]) == CGRect(x: 0, y: 0, width: 50, height: 133), "the larger, as three make no rectangle")
        #expect(WholeGridCorner.grown(place, over: [right.offsetBy(dx: 63, dy: 0), right]).width == 176, "all three in a row")
        #expect(WholeGridCorner.grown(place, over: [right.offsetBy(dx: 20, dy: 0)]) == place, "something is between")
        #expect(WholeGridCorner.grown(place, over: [right.offsetBy(dx: 0, dy: 10)]) == place, "not in line")
        #expect(WholeGridCorner.grown(place, over: [CGRect(x: 53, y: 0, width: 60, height: 30)]) == place, "not as high")
    }

    @Test func aTapChoosesOrGoesRound() {
        for (now, tapped, then) in [(WholeGridLabels.none, WholeGridLabels.names, WholeGridLabels.names), (.names, .icons, .icons),
                                    (.none, .none, .icons), (.icons, .icons, .names), (.names, .names, .none)] {
            #expect(now.choosing(tapped) == then, "\(tapped) when \(now) is on")
        }
    }

    @Test func theChoicesAreSideBySideOrOverEachOther() {
        let wide = WholeGridLabelsSelect.Cut(CGSize(width: 150, height: 44)), high = WholeGridLabelsSelect.Cut(CGSize(width: 60, height: 90))
        #expect(!wide.isStacked && wide.segment == CGSize(width: 50, height: 44) && !wide.words.isSymbolsOnly)
        #expect(high.isStacked && high.segment == CGSize(width: 60, height: 30) && !high.words.isSymbolsOnly)
        #expect(WholeGridLabelsSelect.Cut(CGSize(width: 60, height: 44)).words.isSymbolsOnly, "too narrow for words")
    }

    /// What taps do is said in a word wherever that can be read, also in the narrowest place under a grid.
    @Test func whatTapsDoIsReadUnderTheGrid() {
        for width in Self.widths {
            let panel = WholeGridPanel(width: width - 16, hasLabelsAtRight: false)
            let place = panel.slots.first { $0.control.held == .tool }?.frame.width ?? 0
            let words = SmallWords.own(.tool, width: place)
            #expect(place >= 43.9 && !words.isSymbolsOnly && words.size >= 8, "\(words) in \(place)")
            let font = UIFont.systemFont(ofSize: words.size, weight: .semibold, width: words.isNarrow ? .condensed : .standard)
            #expect(("Everything" as NSString).size(withAttributes: [.font: font]).width <= place - 4, "never cut off")
        }
        #expect(SmallWords.own(.tool, width: 30).isSymbolsOnly)
    }

    /// Larger puzzles than the layouts are for still open, with every button there.
    @Test(arguments: [(7, 8), (8, 12), (6, 14)]) func aLargerPuzzleStillOpens(categories: Int, items: Int) {
        let names = (1...items).map { "Name \($0)" }
        for (_, room) in Puzzle(categories, items, width: 375, names: names).rooms {
            #expect(Self.placed(room)?.slots.count == 10)
            #expect(room.grid.square > 0 && room.grid.view(in: room.most).height > 0)
        }
        let every = LabeledGridLayout.everySection(of: BoardTest.definition(categories: categories, items: items, names: names),
                                                   page: CGSize(width: 359, height: 480))
        #expect(every.part.width > 0 && every.part.height > 0)
    }
}
