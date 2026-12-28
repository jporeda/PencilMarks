// Tests comparing items read from a page with those a category has.

import Foundation
import Testing
@testable import PencilMarks

struct ItemImportTests {
    private let people = SeriesList(name: "People", items: ["Ada", "Benjamin", "Zoë", "Room 1"])

    @Test func namesAreNewKnownOrAskedAbout() {
        let items = ItemImport(["Ada", "ada", "benjamin", "Zoe", "Cy", "Room 2", " ", "Cy"], into: people)
        #expect(items.new == ["Cy", "Room 2"] && items.knownCount == 1)
        #expect(items.conflicts.map(\.name) == ["benjamin", "Zoe"])
        #expect(items.conflicts.map(\.existing) == ["Benjamin", "Zoë"])
        #expect(items.conflicts.map(\.choices.count) == [2, 3], "capitals alone can't make two items")
    }

    @Test(arguments: [("Benjamin", "Benjarnin", true), ("Ada", "Ida", false), ("Lemon", "Melon", false),
                      ("Lemon", "Lernon", false), ("Dottie", "Dotie", true), ("O'Neil", "ONeil", true), ("", "", false)])
    func alikeMeansALetterOrTwo(first: String, second: String, alike: Bool) {
        #expect(ItemImport.areAlike(first, second) == alike)
    }

    @Test func twoAlikeNamesOnThePageAreTwoItems() {
        #expect(ItemImport(["Benjamin", "Benjamina"], into: people).conflicts.isEmpty)
    }

    @Test func theChoicesAreFollowed() throws {
        var list = SeriesList(name: "People", items: ["Benjamin", "Dottie", "Walter"])
        let age = try list.addProperty("Age")
        try list.setValue("9", of: age.id, for: "Benjamin")
        var items = ItemImport(["Benjamina", "Dotie", "Walther", "Cy"], into: list)
        #expect(items.conflicts.map(\.choice) == [nil, nil, nil], "nothing is chosen for the person")
        let before = list
        #expect(throws: ImportChoiceProblem.notChosen) { try items.apply(to: &list) }
        #expect(list == before)
        items.conflicts[0].choice = .change
        items.conflicts[1].choice = .addBoth
        items.conflicts[2].choice = .keep
        try items.apply(to: &list)
        #expect(list.items == ["Benjamina", "Dottie", "Walter", "Dotie", "Cy"])
        #expect(list.value(of: age.id, for: "Benjamina") == "9", "it keeps what is filled in")
    }
}
