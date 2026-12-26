// Tests the choices for making a puzzle and the title numbering rule.

import Testing
@testable import PencilMarks

struct MakePuzzleFormTests {
    @Test func startsWithFourByFourEasySurprise() {
        let request = MakePuzzleForm().request(seed: 7)
        #expect(request == GeneratorRequest(categoryCount: 4, itemCount: 4, difficulty: .easy, seed: 7))
    }

    @Test func requestCarriesTheChoices() {
        var form = MakePuzzleForm()
        form.categoryCount = 6
        form.itemCount = 8
        form.choose(.hard)
        form.themeID = "library"
        #expect(form.request(seed: 1) == GeneratorRequest(categoryCount: 6, itemCount: 8, difficulty: .hard,
                                                          seed: 1, themeID: "library"))
    }

    @Test func hardBecomesMediumAtThreeItemsAndStaysThere() {
        var form = MakePuzzleForm()
        form.choose(.hard)
        form.itemCount = 3
        #expect(form.level == .medium)
        form.itemCount = 4
        #expect(form.level == .medium)
    }

    @Test func hardCannotBeChosenAtThreeItems() {
        var form = MakePuzzleForm()
        form.itemCount = 3
        form.choose(.hard)
        #expect(!form.canChoose(.hard))
        #expect(form.level == .easy)
    }

    @Test func otherLevelsSurviveShrinking() {
        var form = MakePuzzleForm()
        form.itemCount = 3
        #expect(form.level == .easy)
    }

    @Test func everyThemeHasAShortName() {
        for theme in ThemeBank.all {
            #expect(!MakePuzzleForm.name(of: theme).isEmpty)
            #expect(MakePuzzleForm.name(of: theme).count <= 20)
        }
    }

    @Test(arguments: [
        ([], "The Pet Show"),
        (["Another"], "The Pet Show"),
        (["the pet show "], "The Pet Show 2"),
        (["The Pet Show", "The Pet Show 2"], "The Pet Show 3"),
        (["The Pet Show", "The Pet Show 3"], "The Pet Show 2"),
        (["The Pet Show 2"], "The Pet Show")
    ])
    func titlesAreNumberedOnlyWhenTaken(existing: [String], expected: String) {
        #expect(MadeTitle.unique("The Pet Show", among: existing) == expected)
    }
}
