// Tests for choosing a section of the whole grid to zoom in on, how the grid
// slides around it, and what the screen shows after Undo.

import CoreGraphics
import Foundation
@testable import PencilMarks
import Testing

@MainActor
struct SectionChoiceTests {
    private let definition = BoardTest.definition(categories: 6, items: 10, names: nil)
    private let page = CGSize(width: 374, height: 480)

    private func layout(_ labels: WholeGridLabels) -> LabeledGridLayout {
        LabeledGridLayout(definition: definition, labels: labels, page: page, textScale: 1)
    }

    private func targets(_ layout: LabeledGridLayout, hasNames: Bool) -> SectionTargets {
        SectionTargets(geometry: layout.geometry(of: definition), squares: CGPoint(x: layout.left, y: layout.head),
                       titleBand: layout.titleBand, hasNames: hasNames, hasTitleButtons: !hasNames,
                       slope: layout.lean?.slope ?? 0, sideSlope: layout.sideLean?.slope ?? 0)
    }

    // MARK: The mode

    @Test func itStartsAndEndsAndTakesTheSecondTapWhereTheFirstWas() async throws {
        let choice = SectionChoice(), button = CGRect(x: 200, y: 500, width: 150, height: 120)
        #expect(!choice.isOn && !choice.holdsTitleBar)
        choice.start(from: button)
        #expect(choice.isOn && choice.shield == button && choice.holdsTitleBar)
        choice.cancel(at: CGPoint(x: 100, y: 50))
        #expect(!choice.isOn && choice.shield == CGRect(x: 76, y: 26, width: 48, height: 48))
        #expect(!choice.holdsTitleBar, "only a tap in the title bar is followed by another there")
        for _ in 0..<100 where choice.shield != nil { try await Task.sleep(for: .milliseconds(20)) }
        #expect(choice.shield == nil, "only for a moment")
    }

    /// The second tap can reach the button itself, before the screen shows what takes it.
    @Test func aSecondTapOnTheButtonDoesNotEndIt() async throws {
        let choice = SectionChoice(), button = CGRect(x: 200, y: 500, width: 150, height: 120)
        choice.start(from: button)
        choice.cancel(from: button)
        choice.cancel(at: CGPoint(x: 250, y: 550))
        #expect(choice.isOn)
        for _ in 0..<100 where choice.shield != nil { try await Task.sleep(for: .milliseconds(20)) }
        choice.cancel(from: button)
        #expect(!choice.isOn, "a later tap does")
    }

    @Test func aTapInTheTitleBarIsNotFollowedByItsButton() {
        let choice = SectionChoice()
        choice.start(from: .zero)
        choice.cancel()
        #expect(!choice.isOn && choice.holdsTitleBar, "the second tap must not open Help")
    }

    @Test func aChosenSectionEndsIt() {
        let choice = SectionChoice()
        choice.start(from: .zero)
        choice.pressed = definition.blocks[0]
        choice.choose(at: CGPoint(x: 50, y: 50))
        #expect(!choice.isOn && choice.pressed == nil && choice.shield != nil)
    }

    // MARK: Taps

    @Test func everySectionTakesItsTaps() throws {
        for (layout, hasNames) in [(LabeledGridLayout.everySection(of: definition, page: page), false), (layout([.titles, .names]), true)] {
            let targets = targets(layout, hasNames: hasNames)
            for section in definition.blocks {
                let box = try #require(targets.button(of: section))
                for point in [CGPoint(x: box.midX, y: box.midY), CGPoint(x: box.minX + 1, y: box.minY + 1), CGPoint(x: box.maxX - 1, y: box.maxY - 1)] {
                    #expect(targets.target(at: point) == .section(section))
                }
            }
        }
    }

    @Test func aTapJustBesideASectionCountsButNotOnAName() throws {
        let bare = layout(.titles), named = layout([.titles, .names])
        let first = definition.blocks[0]
        #expect(targets(bare, hasNames: false).target(at: CGPoint(x: bare.left - 6, y: bare.head + 40)) == .section(first), "on a title")
        let besideNames = targets(named, hasNames: true)
        #expect(besideNames.target(at: CGPoint(x: named.left - 6, y: named.head + 40)) == .name)
        #expect(besideNames.target(at: CGPoint(x: named.left + 40, y: named.head - 6)) == .name)
        // The last section's right and lower sides are beside the empty corner.
        let last = try #require(definition.section(of: CellAddress(ItemRef(category: 2, item: 0), ItemRef(category: 1, item: 0))))
        let box = try #require(targets(bare, hasNames: false).button(of: last))
        #expect(targets(bare, hasNames: false).target(at: CGPoint(x: box.maxX + 12, y: box.midY)) == .section(last))
        #expect(targets(bare, hasNames: false).target(at: CGPoint(x: box.maxX + 14, y: box.midY)) == .nothing)
    }

    /// Titles that are buttons end the choosing, but just beside a section the tap means the section.
    @Test func aTapOnATitleOnlyCancels() {
        let bare = layout(.titles), targets = targets(bare, hasNames: false)
        #expect(targets.target(at: CGPoint(x: 2, y: bare.head + 40)) == .name, "the side")
        #expect(targets.target(at: CGPoint(x: bare.left + 40, y: 2)) == .name, "the top")
        #expect(targets.target(at: CGPoint(x: bare.left - 5, y: bare.head + 40)) == .section(definition.blocks[0]))
        #expect(targets.target(at: CGPoint(x: 1, y: 1)) == .nothing, "between the bands")
        let named = layout([.titles, .names])
        #expect(self.targets(named, hasNames: true).target(at: CGPoint(x: 2, y: named.head + 40)) == .nothing, "no button with names on")
    }

    /// Without names each title's button is as long as the part of its sections in view, and they meet without a gap.
    @Test func titlesTakeTapsAlongTheirWholeSections() throws {
        func target(_ index: Int, offset: CGFloat) -> [CGFloat]? {
            LabeledGridLayout.titleTarget(at: index, part: 100, offset: offset, room: 250).map { [$0.start, $0.end] }
        }
        #expect((0...2).map { target($0, offset: 0) } == [[0, 100], [100, 200], [200, 250]])
        #expect((0...3).map { target($0, offset: 100) } == [nil, [0, 100], [100, 200], [200, 250]])
        #expect(target(0, offset: 60) == [0, 40])
        // The buttons end where the squares begin.
        let bare = layout(.titles)
        #expect(bare.left == bare.titleBand && bare.head == bare.titleBand)
    }

    @Test func aDragOpensNothing() {
        #expect(!SectionTargets.isDrag(from: .zero, to: CGPoint(x: 5, y: 6)))
        #expect(SectionTargets.isDrag(from: .zero, to: CGPoint(x: 0, y: 8.5)))
    }

    /// Every section is in view and large enough for a finger, whatever the puzzle.
    @Test func everySectionIsInView() {
        for categories in BoardTest.categoryCounts { for items in BoardTest.itemCounts { for width in [CGFloat(359), 374, 424] {
            let definition = BoardTest.definition(categories: categories, items: items, names: BoardTest.longNames)
            let page = CGSize(width: width, height: width * 1.3)
            let layout = LabeledGridLayout.everySection(of: definition, page: page)
            #expect(layout.left + layout.squares.width <= page.width + 0.5 && layout.head + layout.squares.height <= page.height + 0.5)
            #expect(min(layout.part.width, layout.part.height) >= 60, "\(categories)x\(items): \(layout.part)")
        } } }
    }

    /// The two categories on a section can be read where the sections are smallest: six of ten on the narrowest phone.
    @Test func theWordsOnTheSmallestSectionAreWhole() throws {
        let layout = LabeledGridLayout.everySection(of: definition, page: CGSize(width: 359, height: 480))
        let box = try #require(targets(layout, hasNames: false).button(of: definition.blocks[0]))
        #expect(min(box.width, box.height) >= 60, "\(box.size)")
        let ordinary = [["People", "Rooms"], ["Hobbies", "Trains"]], long = [["Birdwatching", "Conservatory"]]
            + BoardTest.longNames.map { [$0, "Bartholomew Winthrop"] }
        for (pairs, least) in [(ordinary, CGFloat(11)), (long, 8)] {
            for pair in pairs {
                let words = SectionWords(pair, tile: box.width), comment: Comment = "\(pair) at \(words.font.pointSize) in \(words.width)"
                #expect(words.font.pointSize >= least, comment)
                for word in pair.flatMap(BoardTextFitting.words) {
                    #expect((word as NSString).size(withAttributes: [.font: words.font]).width <= words.width, comment)
                }
                // Each word at most on a line of its own.
                let lines = CGFloat(pair.flatMap(BoardTextFitting.words).count)
                #expect(lines * words.font.lineHeight + 12 <= box.height, comment)
            }
        }
    }

    // MARK: Sliding

    @Test func theGridStaysWhileHalfOfTheOpenSectionIsInView() {
        let room = CGSize(width: 200, height: 200), whole = CGSize(width: 800, height: 800)
        let frame = CGRect(x: 100, y: 0, width: 100, height: 100)
        func offset(_ x: CGFloat) -> CGFloat {
            LabeledGridLayout.offset(returningTo: frame, in: room, of: whole, from: CGPoint(x: x, y: 0)).x
        }
        #expect(offset(150) == 150, "half of it")
        #expect(offset(160) == 100, "less: as far as needed")
        #expect(offset(0) == 0)
    }

    @Test func undoSlidesOnlyToSquaresOutOfView() {
        let room = CGSize(width: 200, height: 200), whole = CGSize(width: 800, height: 800)
        let section = CGRect(x: 150, y: 0, width: 100, height: 100)
        func offset(_ square: CGRect) -> CGPoint { LabeledGridLayout.offset(showing: [square], of: section, in: room, of: whole, from: .zero) }
        #expect(offset(CGRect(x: 180, y: 0, width: 20, height: 20)) == .zero, "in view, though its section isn't")
        #expect(offset(CGRect(x: 190, y: 0, width: 20, height: 20)) == CGPoint(x: 50, y: 0), "the whole section comes")
        #expect(LabeledGridLayout.offset(showing: [], of: section, in: room, of: whole, from: .zero) == .zero)
    }

    /// The same square is at the top left whichever labels are on.
    @Test func theFirstSquareStaysWhenTheLabelsChange() {
        let first = CGPoint(x: 5, y: 9)
        for labels in WholeGridLabels.combinations {
            let layout = layout(labels), view = layout.view(in: page)
            #expect(layout.firstSquare(at: layout.offset(ofFirst: first, view: view)) == first, "\(labels)")
            let end = layout.offset(ofFirst: CGPoint(x: 49, y: 49), view: view)
            #expect(end.x + view.width <= layout.squares.width + 0.01 && end.y + view.height <= layout.squares.height + 0.01)
        }
    }
}

@MainActor
struct UndoNoticeTests {
    private let session: GridPuzzleSession
    private let undone = UndoNotice()
    private let benHall = TestGrid.cell(0, 1, 1, 4), cyLantern = TestGrid.cell(0, 2, 2, 2)

    init() throws { session = try OpenPuzzle().open() }

    @Test func itShowsWhatChangedAndSaysIt() {
        session.tap(benHall)
        undone.undo(in: session, withoutMotion: true)
        #expect(undone.count == 1 && undone.squares == [benHall])
        #expect(undone.text == "Undone. Ben and Hall is blank again.")
        undone.undo(in: session, withoutMotion: true)
        #expect(undone.count == 1, "nothing is left to undo")
        undone.hide()
        #expect(undone.squares.isEmpty && undone.text == nil)
    }

    @Test func itGoesToTheSectionOfTheChange() throws {
        session.tap(cyLantern)
        session.open(try #require(session.definition.section(of: benHall)))
        undone.undo(in: session, withoutMotion: true)
        #expect(session.place.section.contains(cyLantern))
    }

    /// Crossing out several squares is one step.
    @Test func aSlideGoesBackAsOneStep() throws {
        let squares = (0..<3).map { TestGrid.cell(0, 1, 1, $0) }
        session.slide(over: squares)
        undone.undo(in: session, withoutMotion: true)
        #expect(Set(undone.squares) == Set(squares) && undone.text == "Undone. 3 crosses are gone.")
    }

    @Test func aRestartComesBackWithoutOutlines() {
        session.tap(benHall)
        session.restart()
        undone.undo(in: session, withoutMotion: true)
        #expect(undone.squares.isEmpty && undone.text == "Undone. Your marks and clues are back.")
        #expect(session.work.mark(at: benHall) == .no)
    }
}
