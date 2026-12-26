// Tests the setup form's rules: resizing, clues, unsaved content, Return and wording.

import Testing
@testable import PencilMarks

struct SetupFormTests {
    private func filled() -> SetupForm {
        SetupForm(draft: PuzzleDraft(
            title: "T",
            categories: ["A", "B", "C", "D"].map { name in
                PuzzleCategory(name: name, items: (1...4).map { "\(name)\($0)" })
            },
            clueTexts: []))
    }

    @Test func shrinkingAndGrowingBringsNamesBack() {
        var form = filled()
        let original = form.draft
        form.resize(categoryCount: 3, itemCount: 4)
        form.resize(categoryCount: 3, itemCount: 3)
        form.resize(categoryCount: 3, itemCount: 4)
        form.resize(categoryCount: 4, itemCount: 4)
        #expect(form.draft == original)
    }

    @Test func editsMadeWhileSmallerAreKept() {
        var form = filled()
        form.resize(categoryCount: 4, itemCount: 3)
        form.setItemName("changed", category: 0, item: 0)
        form.setItemName("", category: 0, item: 1)
        form.resize(categoryCount: 3, itemCount: 3)
        form.resize(categoryCount: 4, itemCount: 4)
        #expect(form.draft.categories[0].items == ["changed", "", "A3", "A4"])
        #expect(form.draft.categories[3].items == ["D1", "D2", "D3", "D4"])
    }

    @Test func writingToARemovedFieldDoesNothing() {
        var form = filled()
        form.resize(categoryCount: 3, itemCount: 3)
        let before = form
        form.setCategoryName("x", category: 3)
        form.setItemName("x", category: 0, item: 3)
        #expect(form == before)
        #expect(form.itemName(category: 9, item: 9).isEmpty)
        #expect(form.categoryName(9).isEmpty)
    }

    @Test func unevenImportIsPaddedNotCut() {
        let form = SetupForm(draft: PuzzleDraft(
            title: "", categories: [PuzzleCategory(name: "A", items: ["1", "2", "3", "4", "5"])],
            clueTexts: []))
        #expect(form.categoryCount == 3)
        #expect(form.draft.categories.allSatisfy { $0.items.count == 5 })
        #expect(form.draft.categories[0].items.last == "5")
    }

    @Test(arguments: [
        ["Ada is in the garden.", "Ben is not."],
        ["3: the clock struck.", "Ben is not."],
        ["1. Already numbered", "2. Twice"],
        ["Split\nover lines"],
        []
    ])
    func importedCluesKeepTheirCount(clues: [String]) {
        let expected = SetupForm.clueBoxText(for: clues)
        let form = SetupForm(draft: PuzzleDraft(title: "", categories: [], clueTexts: clues))
        #expect(form.clueText == expected)
        #expect(form.draft.clueTexts.count == clues.count)
    }

    @Test func typingCluesUpdatesTheDraft() {
        var form = filled()
        form.clueText = "one\n\ntwo\n"
        #expect(form.draft.clueTexts == ["one", "two"])
    }

    @Test func contentIsNoticed() {
        var form = SetupForm(draft: .blank())
        #expect(!form.hasContent)
        form.title = "  "
        #expect(!form.hasContent)
        form.resize(categoryCount: 4, itemCount: 4)
        form.setItemName("x", category: 3, item: 0)
        form.resize(categoryCount: 3, itemCount: 4)
        #expect(form.hasContent, "a hidden name would still be lost")
    }

    @Test func returnWalksEveryFieldToTheClues() {
        var field = SetupField.title
        var seen = [field]
        while field != .clues {
            field = field.next(categoryCount: 3, itemCount: 3)
            seen.append(field)
        }
        #expect(seen.count == 1 + 3 * 4 + 1)
        #expect(Set(seen).count == seen.count)
    }

    @Test func lineBreaksNeverReachAName() {
        #expect(SetupText.singleLine("Ada\n", was: "Ada") == ("Ada", true))
        #expect(SetupText.singleLine("A\nda", was: "Ada") == ("Ada", true))
        #expect(SetupText.singleLine("Ada\nBen", was: "") == ("Ada Ben", false))
        #expect(SetupText.singleLine("Ada", was: "Ad") == ("Ada", false))
        // Letters and Return arriving in one edit still count as Return.
        #expect(SetupText.singleLine("Dumbo\n", was: "Dum") == ("Dumbo", true))
    }

    @Test func problemsReadAsPlainWords() {
        var draft = filled().draft
        draft.categories[1].name = ""
        #expect(SetupWording.message(for: .unnamedCategory(1), in: draft) == "Category 2 needs a name.")
        draft.categories[0].items[2] = " "
        #expect(SetupWording.message(for: .unnamedItem(category: 0), in: draft) == "A item 3 needs a name.")
        draft.categories[2].name = "Suspect"
        #expect(SetupWording.message(for: .duplicateItem(category: 2), in: draft)
                == "Two items in Suspect have the same name.")
        #expect(SetupWording.message(for: .duplicateItem(category: 1), in: draft)
                == "Two items in Category 2 have the same name.")
    }
}
