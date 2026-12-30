// What gets into storage: drafts and pasted clue text.

import Foundation
import Testing
@testable import PencilMarks

private func goodDraft(categories: Int = 3, items: Int = 3) -> PuzzleDraft {
    PuzzleDraft(title: "T", categories: TestGrid.definition(categories: categories, items: items).categories,
                clueTexts: [])
}

struct StorageDraftTests {
    @Test(arguments: GridDefinition.categoryCountRange, GridDefinition.itemCountRange)
    func everyAllowedSizeCanBeSaved(categories: Int, items: Int) {
        #expect(goodDraft(categories: categories, items: items).problems.isEmpty)
    }

    @Test func sizesJustOutsideTheLimitsAreRefused() {
        #expect(goodDraft(categories: 2).problems == [.tooFewCategories])
        #expect(goodDraft(categories: 7).problems == [.tooManyCategories])
        #expect(goodDraft(items: 2).problems == [.itemCountOutOfRange])
        #expect(goodDraft(items: 9).problems == [.itemCountOutOfRange])
        #expect(goodDraft(items: 0).problems == [.itemCountOutOfRange])
        #expect(goodDraft(categories: 0).problems == [.tooFewCategories])
    }

    @Test func eachNamingProblemPointsAtItsCategory() {
        var draft = goodDraft()
        draft.title = " \n"
        draft.categories[0].name = "\t"
        draft.categories[1].items[0] = "  "
        draft.categories[2].items[2] = " C2I0 "
        #expect(draft.problems == [.missingTitle, .unnamedCategory(0), .unnamedItem(category: 1),
                                   .duplicateItem(category: 2)])
        draft = goodDraft()
        draft.categories[1].items.removeLast()
        #expect(draft.problems == [.unevenItemCounts])
    }

    @Test func theSameAccentedNameTypedTwoWaysIsADuplicate() {
        var draft = goodDraft()
        draft.categories[0].items = ["Ren\u{E9}", "Rene\u{301}", "Rene"]
        #expect(draft.problems == [.duplicateItem(category: 0)])
    }

    @Test func cleaningTrimsNamesAndDropsEmptyCluesButKeepsIdentity() {
        var draft = goodDraft()
        draft.title = "  T \n"
        draft.categories[0].name = " A "
        draft.categories[0].items[0] = " x \n"
        draft.clueTexts = [" one ", "", " \n ", "two  words"]
        let clean = draft.cleaned
        #expect(clean.title == "T")
        #expect(clean.categories[0].name == "A")
        #expect(clean.categories[0].items[0] == "x")
        #expect(clean.categories.map(\.id) == draft.categories.map(\.id))
        #expect(clean.clueTexts == ["one", "two  words"])
    }

    @Test func shrinkingAndGrowingKeepsTheNamesThatFit() {
        var draft = goodDraft(categories: 4, items: 4)
        draft.resize(categoryCount: 3, itemCount: 3)
        #expect(draft == goodDraftKeepingIDs(draft))
        draft.resize(categoryCount: 4, itemCount: 4)
        #expect(draft.categories[0].items == ["c0i0", "c0i1", "c0i2", ""])
        #expect(draft.categories[3].items == ["", "", "", ""])
    }

    private func goodDraftKeepingIDs(_ draft: PuzzleDraft) -> PuzzleDraft {
        var expected = goodDraft()
        for index in expected.categories.indices { expected.categories[index].id = draft.categories[index].id }
        return expected
    }
}

struct StorageClueTextTests {
    @Test func numbersInsideSentencesStayPut() {
        let text = "1. At 3 pm, Ada left.\n2. The 2nd guest had 10 coins.\nand 4 keys"
        #expect(ClueTextParser.clues(from: text)
                == ["At 3 pm, Ada left.", "The 2nd guest had 10 coins. and 4 keys"])
        let unnumbered = "At 3 pm, Ada left.\n3 guests stayed.\n1990 was the year."
        #expect(ClueTextParser.clues(from: unnumbered)
                == ["At 3 pm, Ada left.", "3 guests stayed.", "1990 was the year."])
    }

    @Test func twoAndThreeDigitNumbersAreRemoved() {
        #expect(ClueTextParser.clues(from: "9. Nine\r\n10. Ten\r\n11) Eleven\n(100) Hundred\n12: Twelve")
                == ["Nine", "Ten", "Eleven", "Hundred", "Twelve"])
    }

    @Test(arguments: ["", "   ", "\n\n \t\n", "1.\n2)\n"])
    func blankInputGivesNoClues(text: String) {
        #expect(ClueTextParser.clues(from: text).isEmpty)
    }

    @Test func aHeadingBeforeTheFirstNumberIsKeptOnItsOwn() {
        #expect(ClueTextParser.clues(from: "Clues\n1. One") == ["Clues", "One"])
        #expect(ClueTextParser.clues(from: "- Ada sang\nin the hall.\n- Ben left.") == ["Ada sang in the hall.", "Ben left."])
        #expect(ClueTextParser.clues(from: "Ada sang.\n- Ben left.") == ["Ada sang.", "- Ben left."])
    }

    @Test(arguments: ["9:00 was when Ben left.", "1.5 miles separate the houses."])
    func aLineStartingWithATimeOrDecimalKeepsIt(line: String) {
        let clues = ClueTextParser.clues(from: "Ada sang.\n" + line)
        #expect(clues == ["Ada sang.", line])
    }

    @Test func aNumberOnItsOwnLineLeavesNoLeadingSpace() {
        let clues = ClueTextParser.clues(from: "1.\nAda sang.\n2.\nBen left.")
        #expect(clues == ["Ada sang.", "Ben left."])
    }
}
