// Tests the choices for making a random puzzle and the title numbering rule.

import Testing
@testable import PencilMarks

struct MakePuzzleFormTests {
    @Test func requestCarriesTheSizeAndLeavesTheThemeToTheSeed() {
        var form = MakePuzzleForm()
        #expect(form.categoryCount == 4 && form.itemCount == 4)
        form.categoryCount = 6
        form.itemCount = 8
        let request = form.request(seed: 7)
        #expect(request.categoryCount == 6 && request.itemCount == 8 && request.seed == 7)
        #expect(request.themeID == nil)
        #expect(request == form.request(seed: 7), "one seed gives one puzzle")
    }

    @Test func theSeedDrawsEveryLevelTheSizeCanHave() {
        var form = MakePuzzleForm()
        #expect(Set((0..<100).map { form.request(seed: $0).difficulty }) == [.easy, .medium, .hard])
        form.itemCount = 3
        #expect(Set((0..<100).map { form.request(seed: $0).difficulty }) == [.easy, .medium])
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
