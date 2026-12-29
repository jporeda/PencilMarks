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
            let each = WholeGridRoom.each(request: request, room: room)
            rooms = WholeGridLabels.combinations.compactMap { labels in each[labels].map { (labels, $0) } }
        }
    }

    /// Every size a puzzle can have, on every width of phone, with every length of names.
    /// Worked out once for all the tests, as it takes a while.
    private static let puzzles: [Puzzle] = BoardTest.categoryCounts.flatMap { categories in
        (3...8).flatMap { items in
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
    @Test func theBottomRightStaysWithAllLabels() {
        Self.everyPuzzle { puzzle in
            let frames = puzzle.rooms.compactMap { Self.fromBottomRight(.labels, in: $0.room) }
            #expect(frames.count == 8, puzzle.comment)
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
                #expect((sides.min() ?? 0) >= (isUsual ? (labels == [.titles, .icons, .names] ? 41 : 42.5) : 30), "\(sides.min() ?? 0), \(labels), \(puzzle.comment)")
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
        let manor = try #require(Puzzle(4, 5, width: 390, names: nil).rooms.first { $0.labels == .titles }).room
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
        let rooms = [74, 71, 69, 66, 63, 60, 57, 54].map { CGSize(width: $0, height: $0 * 1.6) }
            .map { WholeGridCorner.Room(part: $0, columns: 5) }
        #expect(WholeGridCorner.sharing(rooms, textScale: 1).count == rooms.count)
        // The best of several, as other work on the computer only ever adds time.
        let time = (0..<5).map { _ in
            ContinuousClock().measure { _ = WholeGridCorner.sharing(rooms, textScale: 1) }
        }.min() ?? .zero
        #expect(time < .milliseconds(100), "\(time)")
    }

    // MARK: What is in the places

    /// The places stay as they were arranged for ten buttons. Four buttons have one each, and Zoom, the choice of labels
    /// and the three that share Zoom's old place have more or less.
    @Test func theButtonsChangePlacesWithoutMovingAny() {
        let held = Dictionary(uniqueKeysWithValues: WholeGridCorner.Control.allCases.map { ($0, $0.held) })
        #expect(held == [.tool: .clues, .undo: .matches, .labels: .notes, .highlight: .labels,
                         .clues: nil, .matches: nil, .notes: nil, .zoom: nil, .category: nil, .crossOut: nil])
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

    /// Zoom is where what taps do, Undo and Highlight were, and those are in the place it was arranged for.
    @Test func zoomAndTheThreeButtonsHaveChangedPlaces() {
        Self.everyPuzzle { puzzle in
            var arrangements: [Bool: Set<Set<WholeGridCorner.Control>>] = [:]
            for (labels, room) in puzzle.rooms {
                guard let (slots, _) = Self.placed(room) else { continue }
                let comment: Comment = "\(labels), \(puzzle.comment)"
                let buttons = WholeGridCorner.buttons(in: slots)
                func frame(_ control: WholeGridCorner.Control, of all: [Slot]) -> CGRect { all.first { $0.control == control }?.frame ?? .null }
                let zoom = frame(.zoom, of: buttons), filled = Set(slots.filter { zoom.insetBy(dx: -0.5, dy: -0.5).contains($0.frame) }.map(\.control))
                #expect(filled.isSubset(of: [.clues, .matches, .notes, .category, .crossOut]) && filled.contains(.clues), comment)
                let area = slots.filter { filled.contains($0.control) }.reduce(0) { $0 + $1.frame.width * $1.frame.height }
                #expect(area > zoom.width * zoom.height * 0.9, "more than its places and the gaps, \(comment)")
                let isInCorner = if case .all = room.place { true } else { false }
                arrangements[isInCorner, default: []].insert(filled)
                // Together the three fill the place, and none is over another button.
                let three = [WholeGridCorner.Control.tool, .undo, .highlight].map { frame($0, of: buttons) }, place = frame(.zoom, of: slots)
                #expect(three.reduce(CGRect.null) { $0.union($1) }.insetBy(dx: -0.5, dy: -0.5).contains(place) && three.allSatisfy { place.insetBy(dx: -0.5, dy: -0.5).contains($0) }, comment)
                #expect(three[0].width >= max(three[1].width, three[2].width) - 0.5, "the longest word has the widest place, \(comment)")
                for (index, one) in buttons.enumerated() {
                    #expect(!buttons.dropFirst(index + 1).contains { $0.frame.insetBy(dx: 1, dy: 1).intersects(one.frame) }, comment)
                }
                // Larger than any other single button, or in 3 categories as large as the largest.
                let others = buttons.filter { $0.control != .zoom && $0.control != .labels }.map { $0.frame.width * $0.frame.height }
                let least: CGFloat = puzzle.definition.categories.count == 3 ? 0.98 : 1.4
                #expect(zoom.width * zoom.height >= (others.max() ?? 0) * least, "\(buttons.map(\.frame)), \(comment)")
                // Its words are whole while a section is chosen.
                let words = ZoomWords(button: zoom.size), room = CGSize(width: zoom.width - 6, height: zoom.height - 6)
                #expect(words.measured.width <= room.width && words.measured.height <= room.height, "\(words) in \(zoom.size), \(comment)")
            }
            #expect(arrangements.values.allSatisfy { $0.count == 1 }, "\(arrangements), \(puzzle.comment)")
        }
    }

    @Test func threeButtonsShareAFrame() {
        let wide = WholeGridCorner.sharing(CGRect(x: 10, y: 5, width: 156, height: 60))
        #expect(wide.map(\.control) == [.tool, .undo, .highlight] && wide.allSatisfy { $0.frame.size == CGSize(width: 50, height: 60) })
        #expect(wide.map(\.frame.minX) == [10, 63, 116])
        let square = WholeGridCorner.sharing(CGRect(x: 0, y: 0, width: 91, height: 91))
        #expect(square.map(\.control) == [.undo, .highlight, .tool])
        #expect(square.map(\.frame.size) == [CGSize(width: 44, height: 44), CGSize(width: 44, height: 44), CGSize(width: 91, height: 44)])
    }

    @Test func aBlockOfPlacesIsOne() {
        let four = [CGPoint(x: 0, y: 0), CGPoint(x: 53, y: 0), CGPoint(x: 0, y: 43), CGPoint(x: 53, y: 43)].map { CGRect(origin: $0, size: CGSize(width: 50, height: 40)) }
        #expect(WholeGridCorner.largest(of: four) { _ in true } == CGRect(x: 0, y: 0, width: 103, height: 83))
        #expect(WholeGridCorner.largest(of: Array(four.dropLast())) { _ in true } == CGRect(x: 0, y: 0, width: 50, height: 83), "three make no rectangle")
        #expect(WholeGridCorner.largest(of: four) { _ in false } == nil)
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
                #expect(filled.contains(.highlight) && filled.isSubset(of: [.highlight, .category, .crossOut, .notes]), comment)
                let area = slots.filter { filled.contains($0.control) }.reduce(0) { $0 + $1.frame.width * $1.frame.height }
                #expect(area > frame.width * frame.height * 0.9, "more than its places and the gaps, \(comment)")
                #expect(!buttons.contains { $0.control != .labels && $0.frame.insetBy(dx: 1, dy: 1).intersects(frame) }, comment)
                let cut = WholeGridLabelsToggles.Cut(frame.size)
                let isInCorner = if case .all = room.place { true } else { false }
                arrangements[isInCorner, default: []].insert(filled)
                stacked[isInCorner, default: []].insert(cut.isStacked)
                // Its words are whole.
                let font = UIFont.systemFont(ofSize: cut.words.size, weight: .semibold, width: cut.words.isNarrow ? .condensed : .standard)
                for word in WholeGridLabels.each.map(\.word) where !cut.words.isSymbolsOnly {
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

    @Test func theChoicesAreSideBySideOrOverEachOther() {
        let wide = WholeGridLabelsToggles.Cut(CGSize(width: 150, height: 44)), high = WholeGridLabelsToggles.Cut(CGSize(width: 60, height: 90))
        #expect(!wide.isStacked && wide.segment == CGSize(width: 50, height: 44) && !wide.words.isSymbolsOnly)
        #expect(high.isStacked && high.segment == CGSize(width: 60, height: 30) && !high.words.isSymbolsOnly)
        #expect(WholeGridLabelsToggles.Cut(CGSize(width: 60, height: 44)).words.isSymbolsOnly, "too narrow for words")
    }

    /// What taps do is said in a word, also under a grid.
    @Test func whatTapsDoIsReadUnderTheGrid() {
        for width in Self.widths {
            let panel = WholeGridPanel(width: width - 16, hasLabelsAtRight: false)
            let place = WholeGridCorner.buttons(in: panel.slots).first { $0.control == .tool }?.frame.width ?? 0
            let words = SmallWords.own(.tool, width: place)
            #expect(place >= 90.9 && words.size >= 13, "\(words) in \(place)")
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
