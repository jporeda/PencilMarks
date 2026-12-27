// Tests for the smaller sums of the puzzle screen: the whole grid's page,
// the title, the pair buttons, the answer's table and the clue card.

import CoreGraphics
import Testing
@testable import PencilMarks

@MainActor
struct PuzzleScreenTests {
    private func wholeGrid(_ categories: Int, _ items: Int, width: CGFloat = 370, size: CGFloat = 13,
                           names: [String]? = nil) -> WholeGridLayout {
        WholeGridLayout(definition: BoardTest.definition(categories: categories, items: items, names: names),
                        width: width, text: BoardFonts.measurer(size: size))
    }

    @Test func theWholeGridShowsMarksOnlyWhenTheyCanBeMadeOut() {
        #expect(wholeGrid(3, 4).showsMarks)
        #expect(wholeGrid(4, 5).showsMarks)
        #expect(!wholeGrid(5, 5).showsMarks)
        #expect(!wholeGrid(6, 8).showsMarks)
    }

    @Test func theWholeGridFitsEveryPhone() {
        for width in [CGFloat(343), 358, 370, 408] {
            for size in [CGFloat(13), 22] {
                for categories in 3...6 {
                    let layout = wholeGrid(categories, 5, width: width, size: size)
                    #expect(layout.sideWidth + layout.part * CGFloat(categories - 1) <= width)
                    #expect(layout.part >= 40)
                }
            }
        }
    }

    @Test func aShortTitleIsLargeAndALongOneIsWhole() {
        #expect(PuzzleTitle.fontSize(for: "Manor 15", width: 146, isLargestText: false) == 17)
        #expect(PuzzleTitle.fontSize(for: "Manor 15", width: 146, isLargestText: true) == 28)
        for title in BoardTest.longNames {
            for isLargest in [false, true] {
                let size = PuzzleTitle.fontSize(for: title, width: 120, isLargestText: isLargest)
                let text = BoardFonts.measurer(size: size)
                #expect(BoardTextFitting.lineCount(of: title, width: 120, text: text) <= 2, "\(title)")
                #expect(BoardTextFitting.words(of: title).allSatisfy { text.wordWidth($0) <= 120 }, "\(title)")
            }
        }
    }

    @Test func pairButtonsGoUnderEachOtherWhenTheirNamesDoNotFit() {
        func size(_ titles: [String], _ scale: CGFloat) -> CGFloat? {
            CluePairButtons.fontSize(for: titles, width: 330, gap: 12, textScale: scale)
        }
        #expect(size(["Dot and Library", "Dot and Cherry"], 1) == 15)
        #expect(size(["Dot and Library", "Dot and Cherry"], 3.2) == nil)
        #expect(size(Array(repeating: "Ada and Hall", count: 4), 1) == nil)
        #expect(size([], 1) == nil)
    }

    /// Buttons under each other are higher than the box, so they scroll with the clue.
    @Test func pairButtonsStayUnderTheClueOnlySideBySide() {
        let titles = ["Dot and Library", "Dot and Cherry", "Library and Cherry"]
        func isBelow(_ height: CGFloat, _ scale: CGFloat) -> Bool {
            ClueBoxMetrics.showsPairsBelow(titles, in: CGSize(width: 374, height: height), textScale: scale)
        }
        #expect(isBelow(200, 1) && isBelow(ClueBoxMetrics.withPairs, 1))
        #expect(!isBelow(100, 1))
        #expect(!isBelow(200, 1.6))
    }

    @Test func theAnswersTableSharesTheWidthOrGivesWayToAList() throws {
        let definition = BoardTest.definition(categories: 4, items: 5)
        let summary = ResultsSummary(definition: definition,
                                     evaluation: GridInference.evaluate(definition: definition, marks: [:], help: .none))
        let text = BoardFonts.measurer(size: 15)
        let columns = try #require(SolvedTable.columns(for: summary, width: 340, gap: 10, text: text))
        #expect(columns.count == 4)
        let total: CGFloat = columns.reduce(0, +)
        #expect(abs(total - 310) < 0.01)
        #expect(SolvedTable.columns(for: summary, width: 120, gap: 10, text: text) == nil)
    }

    @Test func aPlainMarkDoesNotTakeTheClueCardsPlace() throws {
        let container = try PuzzleStore.makeContainer(inMemory: true)
        let record = try PuzzleStore(context: container.mainContext).addSamplePuzzle()
        let session = try GridPuzzleSession(record: record, context: container.mainContext)
        let square = session.definition.blocks[0].address(rowItem: 0, columnItem: 0)
        session.tap(square)
        #expect(!ClueCard.isWorthShowing(try #require(session.status), in: session))
        session.choose(.match)
        #expect(!ClueCard.isWorthShowing(try #require(session.status), in: session))
        session.tap(square)
        #expect(ClueCard.isWorthShowing(try #require(session.status), in: session), "it offers to cross out the others")
        // The session saves to a store that lives only as long as this.
        withExtendedLifetime(container) {}
    }
}
