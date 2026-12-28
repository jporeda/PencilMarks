// Tests for the smaller sums of the puzzle screen: the title,
// the pair buttons, the answer's table and the clue card.

import CoreGraphics
import Testing
@testable import PencilMarks

@MainActor
struct PuzzleScreenTests {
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

    @Test func pairButtonsTakeAsFewRowsAsTheirNamesAllow() {
        func rows(_ titles: [String], _ scale: CGFloat) -> [Int] {
            let layout = CluePairButtons.Arrangement(titles: titles, width: 330, textScale: scale)
            return [layout.columns, layout.rows]
        }
        #expect(rows(["Dot and Library", "Dot and Cherry"], 1) == [2, 1])
        #expect(rows(["Dot and Library", "Dot and Cherry"], 3.2) == [1, 2])
        #expect(rows(Array(repeating: "Ada and Hall", count: 4), 1) == [3, 2])
        #expect(rows(Array(repeating: "Bartholomew and Conservatory", count: 3), 1) == [2, 2])
    }

    @Test func pairButtonsStayUnderTheClueWhereTwoLinesFitOverThem() {
        let titles = ["Dot and Library", "Dot and Cherry", "Library and Cherry"]
        func pairs(_ height: CGFloat, _ scale: CGFloat) -> ClueBoxMetrics.Pairs {
            ClueBoxMetrics.pairs(titles, in: CGSize(width: 374, height: height), textScale: scale)
        }
        #expect(pairs(200, 1) == .below && pairs(152, 1) == .below)
        #expect(pairs(140, 1) == .withWords)
        #expect(pairs(200, 1.6) == .sliding, "two rows don't fit, one does")
    }

    @Test func aClueThatGoesOnIsCutBetweenLines() {
        let line = BoardFonts.measurer(size: 17).lineHeight, top = ClueBoxMetrics.aroundWords
        #expect(ClueBoxMetrics.wholeLines(in: top + line * 2.6, textScale: 1) == top + line * 2)
        #expect(ClueBoxMetrics.wholeLines(in: top + line * 3, textScale: 1) == top + line * 3)
        #expect(ClueBoxMetrics.wholeLines(in: 10, textScale: 1) == top + line, "one line at the least")
    }

    @Test func theClueBoxGrowsUpToTheChosenLines() {
        func height(_ words: Int, _ lines: Int?) -> CGFloat {
            let text = Array(repeating: "Ada was never there.", count: words).joined(separator: " ")
            return ClueBoxHeight(contents: [.init(place: "1/1", text: text, note: "", pairs: [])], width: 374,
                                 category: .large, lines: lines).largest
        }
        #expect(height(20, 3) < height(20, 4) && height(20, 6) < height(20, nil))
        #expect(height(1, 3) == height(1, nil), "a short clue takes no more than it needs")
        #expect(abs(height(20, 3) - (3 * 20.3 + 10 + 44)) < 3)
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
