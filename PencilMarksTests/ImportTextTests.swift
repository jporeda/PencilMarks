// Tests for the pure import rules: cleaning read text, reading order and drafts.

import Testing
@testable import PencilMarks

struct ImportTextCleanerTests {
    @Test func wrappedMagazineCluesBecomeTheRightClues() {
        let page = """
        1.  Of Ada and the person in the li-
        brary, one arrived at
        4:30 and the other drank tea.
        2 . Ben sat next to Jean-
        Paul, who paid
        3.50 for lunch.
        - 47 -
        |
        3. The gardener is not Cleo.
        48
        """
        #expect(ClueTextParser.clues(from: ImportTextCleaner.clean(page)) == [
            "Of Ada and the person in the library, one arrived at 4:30 and the other drank tea.",
            "Ben sat next to Jean-Paul, who paid 3.50 for lunch.",
            "The gardener is not Cleo."
        ])
    }

    @Test(arguments: ["12", "Page 7", "page 7 of 9", "- 12 -", "x", ".", "□□"])
    func junkLinesAreDropped(junk: String) {
        #expect(ImportTextCleaner.clean("Ada likes tea.\n\(junk)") == "Ada likes tea.")
    }

    @Test func numberInTheMiddleOfASentenceIsKept() {
        #expect(ImportTextCleaner.clean("Ada lives at number\n12\non the hill.") == "Ada lives at number\n12\non the hill.")
    }

    @Test func bulletsBecomeNumbersSoWrappedLinesStayTogether() {
        let cleaned = ImportTextCleaner.clean("• Ada likes\ntea.\n● Ben does not.")
        #expect(ClueTextParser.clues(from: cleaned) == ["Ada likes tea.", "Ben does not."])
    }

    @Test func unnumberedDecimalsAreLeftOnTheirOwnLines() {
        #expect(ImportTextCleaner.clean("Ada paid\n3.50 today.") == "Ada paid\n3.50 today.")
    }

    @Test func emptyAndBlankTextGiveNothing() {
        #expect(ImportTextCleaner.clean("") == "")
        #expect(ImportTextCleaner.clean(" \n\t\n") == "")
    }
}

struct ImportDraftBuilderTests {
    @Test func obviousHeadingBecomesTheTitle() {
        let draft = ImportDraftBuilder.draft(from: "The Garden Party\nClues:\n1. Ada likes tea.\n2. Ben does not.")
        #expect(draft.title == "The Garden Party")
        #expect(draft.clueTexts == ["Ada likes tea.", "Ben does not."])
    }

    @Test(arguments: ["Five friends met for lunch.", "who sat where", "Then Ada left early"])
    func ordinaryFirstLineIsNotATitle(line: String) {
        #expect(ImportDraftBuilder.draft(from: "\(line)\n1. Ben left.").title == "")
    }

    @Test func unnumberedTextHasNoTitleAndOneCluePerLine() {
        let draft = ImportDraftBuilder.draft(from: "Ada Likes Tea\nBen does not.")
        #expect(draft.title.isEmpty)
        #expect(draft.clueTexts.count == 2)
    }

    @Test func gridIsLeftBlank() {
        let draft = ImportDraftBuilder.draft(from: "1. Ada likes tea.")
        let blank = PuzzleDraft.blank()
        #expect(draft.categories.map(\.items) == blank.categories.map(\.items))
        #expect(draft.categories.allSatisfy { $0.name.isEmpty })
    }
}

struct ImportReadingOrderTests {
    private func box(_ text: String, _ x: Double, _ y: Double, _ width: Double) -> ImportTextBox {
        ImportTextBox(text: text, x: x, y: y, width: width, height: 0.03)
    }

    @Test func twoColumnsAreReadOneAfterTheOtherUnderTheHeading() {
        let boxes = [
            box("Heading", 0.05, 0.05, 0.9),
            box("L1", 0.05, 0.2, 0.4), box("R1", 0.55, 0.2, 0.4),
            box("L2", 0.05, 0.3, 0.4), box("R2", 0.55, 0.3, 0.35),
            box("L3", 0.05, 0.4, 0.3), box("R3", 0.55, 0.4, 0.4)
        ]
        #expect(ImportReadingOrder.lines(from: boxes.shuffled()) == ["Heading", "L1", "L2", "L3", "R1", "R2", "R3"])
    }

    @Test func clueNumbersStayWithTheirLines() {
        let boxes = (1...4).flatMap { n in
            [box("\(n).", 0.05, Double(n) * 0.1, 0.03), box("clue \(n)", 0.12, Double(n) * 0.1, 0.7)]
        }
        #expect(ImportReadingOrder.lines(from: boxes) == ["1. clue 1", "2. clue 2", "3. clue 3", "4. clue 4"])
    }

    @Test func noBoxesGiveNoLines() {
        #expect(ImportReadingOrder.lines(from: []).isEmpty)
    }
}
