// Tests for choosing a section of the whole grid to zoom in on.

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
        for (layout, hasNames) in [(layout(.titles), false), (layout([.titles, .names]), true)] {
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

    @Test func titleButtonsEndWhereTheSquaresBegin() {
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
            let layout = LabeledGridLayout(definition: definition, labels: .titles, page: page, textScale: 1)
            #expect(layout.left + layout.squares.width <= page.width + 0.5 && layout.head + layout.squares.height <= page.height + 0.5)
            #expect(min(layout.part.width, layout.part.height) >= 60, "\(categories)x\(items): \(layout.part)")
        } } }
    }

    /// The two categories on a section can be read where the sections are smallest: six of ten on the narrowest phone.
    @Test func theWordsOnTheSmallestSectionAreWhole() throws {
        let layout = LabeledGridLayout(definition: definition, labels: .titles, page: CGSize(width: 359, height: 480), textScale: 1)
        let box = try #require(targets(layout, hasNames: false).button(of: definition.blocks[0]))
        #expect(min(box.width, box.height) >= 60, "\(box.size)")
        let ordinary = [["People", "Rooms"], ["Hobbies", "Trains"]], long = [["Birdwatching", "Conservatory"]]
            + BoardTest.longNames.map { [$0, "Bartholomew Winthrop"] }
        for (pairs, least) in [(ordinary, CGFloat(11)), (long, 7)] {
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

    /// No word of a category is broken, on a section or beside the grid, however narrow names and icons make the sections.
    @Test func noWordOfACategoryIsBrokenInTheLargestPuzzle() throws {
        for itemNames in [nil, BoardTest.longNames] { for categories in [BoardTest.longNames, ["Birdwatching", "Conservatory", "People", "Rooms", "Trains", "Hobbies"]] {
            let items = BoardTest.definition(categories: 6, items: 8, names: itemNames)
            let definition = GridDefinition(categories: zip(categories, items.categories).map { PuzzleCategory(name: $0, items: $1.items) })
            for labels in WholeGridLabels.combinations { for width in [CGFloat(359), 374, 386, 424] {
                let layout = LabeledGridLayout(definition: definition, labels: labels, page: CGSize(width: width, height: 480), textScale: 1)
                let box = try #require(targets(layout, hasNames: labels.contains(.names)).button(of: definition.blocks[0]))
                let words = SectionWords(categories, tile: box.width), comment: Comment = "\(labels.rawValue), \(width): \(words.font.pointSize) in \(words.width), titles \(layout.titleSize) in \(layout.part.width)"
                for word in definition.categories.map(\.name).flatMap(BoardTextFitting.words) {
                    #expect((word as NSString).size(withAttributes: [.font: words.font]).width <= words.width, comment)
                }
                guard labels.contains(.titles) else { continue }
                #expect(BoardTextFitting.minimalWidth(for: definition.categories.map(\.name), lines: layout.titleLines, text: BoardFonts.measurer(size: layout.titleSize))
                    <= layout.part.width - 4, comment)
            } }
        } }
    }
}
