// Tests an item's icon: which one a name gets, keeping it through edits and
// saving, and the rules of the box that changes one.

import Foundation
import Testing
import UIKit
@testable import PencilMarks

struct ItemIconTests {
    private let star = ItemIcon(symbol: "star.fill", color: .blue)

    @Test func everySymbolExistsOnceAndHasAName() {
        #expect(Set(ItemIconBank.all.map(\.symbol)).count == ItemIconBank.all.count)
        for choice in ItemIconBank.all {
            #expect(UIImage(systemName: choice.symbol) != nil, "\(choice.symbol) is not a symbol")
            #expect(!choice.name.isEmpty)
        }
    }

    @Test(arguments: [("Cat", "cat.fill"), ("the old KEYS", "key.fill"), ("Red Car", "car.fill"),
                      ("Teapot", "cup.and.saucer.fill"), ("Old Lanterns", "lamp.desk.fill"), ("Compass", "map.fill")])
    func aKnownWordGetsItsSymbol(name: String, symbol: String) {
        #expect(ItemIcon.suggested(for: name).symbol == symbol)
    }

    @Test func aColorInTheNameIsUsed() {
        #expect(ItemIcon.suggested(for: "Red Car").color == .red)
    }

    @Test func otherNamesGetVariedIconsThatNeverChange() {
        let names = ["Ada", "Ben", "Cy", "Dot", "Eve", "Flo", "Gus", "Hal"]
        #expect(Set(names.map { ItemIcon.suggested(for: $0) }).count > 4)
        #expect(ItemIcon.suggested(for: " ada ") == ItemIcon.suggested(for: "Ada"))
    }

    // MARK: In a list

    @Test func anItemKeepsItsIconWhenRenamedAndLosesItWhenRemoved() throws {
        var list = SeriesList(name: "People")
        try list.addItem("Ada", icon: star)
        try list.changeItem(at: 0, to: "Adah")
        #expect(list.icon(for: "adah") == star)
        try list.removeItem(at: 0)
        #expect(list.icons.isEmpty)
    }

    @Test func iconsAreSavedAndListsFromBeforeIconsStillOpen() throws {
        var list = SeriesList(name: "People")
        try list.addItem("Ada", icon: star)
        #expect(try JSONDecoder().decode(SeriesList.self, from: JSONEncoder().encode(list)) == list)
        let old = Data(#"{"id":"\#(UUID().uuidString)","name":"People","items":["Ada"]}"#.utf8)
        let opened = try JSONDecoder().decode(SeriesList.self, from: old)
        #expect(opened.items == ["Ada"])
        #expect(opened.icon(for: "Ada") == .suggested(for: "Ada"))
    }

    // MARK: Adding a category

    @Test func aCategoryIsAddedWithItsItems() throws {
        var list = SeriesList(name: " People ")
        try list.addItem("Ada", icon: star)
        var series = PuzzleSeries(name: "Manor")
        try series.addList(list)
        #expect(series.lists[0].name == "People")
        #expect(series.lists[0].icon(for: "Ada") == star)
    }

    @Test func aCategoryNameMayNotBeEmptyOrTaken() {
        var series = PuzzleSeries(name: "Manor", lists: [SeriesList(name: "People")])
        #expect(series.problemWithList(named: "  ") == .missingListName)
        #expect(series.problemWithList(named: " people") == .duplicateListName)
        #expect(series.problemWithList(named: "Places") == nil)
        #expect(throws: SeriesProblem.duplicateListName) { try series.addList(SeriesList(name: "PEOPLE")) }
    }

    // MARK: Letters

    @Test(arguments: [("Ada", "A"), ("van Dijk", "D"), ("Ünal", "Ü"), ("ada", "A"), ("the 4 cats", "T"),
                      ("42", "4"), ("ßen", "ß")])
    func aNamesLetterIsItsFirstCapitalOrItsFirstLetter(name: String, letter: String) {
        #expect(ItemIcon.letter(in: name) == letter)
    }

    @Test func aNameNoWordMatchesGetsItsLetterAndAnEmptyOneHasNone() {
        #expect(ItemIcon.suggested(for: "Alexandra Montgomery").isLetter)
        #expect(ItemIcon.letter(in: "  ") == nil)
    }

    @Test func namesWithOneLetterStartWithDifferentColorsWhileTheyLast() {
        let names = (1...12).map { "Ann \($0)" }
        let list = SeriesList(name: "People", items: names)
        let colors = names.map { list.icon(for: $0).color }
        #expect(Set(colors.prefix(11)).count == 11, "eleven colors, none twice")
        var typed = SeriesList(name: "People")
        for name in names { typed.addItems([name]) }
        #expect(typed.icons == list.icons, "one at a time or all at once")
    }

    @Test func aColorInTheNameWinsOverADifferentOne() throws {
        let list = SeriesList(name: "Hues", items: ["Blue Ann", "Blue Abe"])
        #expect(list.items.map { list.icon(for: $0).color } == [.blue, .blue])
    }

    @Test func anIconThisAppDoesNotKnowIsReadAsALetter() throws {
        let saved = Data(#"{"id":"\#(UUID().uuidString)","name":"People","items":["Ada","Ben","Cy"],"icons":"#.utf8)
            + Data(#"{"ada":{"symbol":"letter","color":"teal"},"ben":{"symbol":"gone.fill","color":"mauve"},"cy":{}}}"#.utf8)
        let list = try JSONDecoder().decode(SeriesList.self, from: saved)
        #expect(list.icon(for: "Ada") == ItemIcon(symbol: ItemIcon.letterSymbol, color: .teal))
        #expect(list.items.allSatisfy { list.icon(for: $0).isLetter })
        #expect(list.icon(for: "Ben").color == .gray)
    }

    // MARK: The chooser

    @Test func searchingFindsSymbolsByWhatTheyShowAndByTheirWords() {
        #expect(ItemIconBank.search("coffee").map(\.name) == ["Cup"])
        #expect(ItemIconBank.search(" Cu").map(\.name).contains("Cup"))
        #expect(ItemIconBank.search("zzz").isEmpty)
    }

    @Test func suggestionsComeFromTheNameThenItsCategory() {
        let names = ItemIconBank.suggestions(for: "Cat Woman", inCategory: "people").map(\.name)
        #expect(names == ["Person", "Cat", "Walker", "Crown"])
        #expect(ItemIconBank.suggestions(for: "Ada", inCategory: "Suspects").isEmpty)
    }

    // MARK: The box

    @Test func changingAnItemStartsWithItsNameAndIconAndSavesOnce() throws {
        var list = SeriesList(name: "People", items: ["Ben"])
        try list.addItem("Ada", icon: star)
        var entry = ItemEntry(ItemPopupRequest(1, in: list))
        #expect(entry.text == "Ada" && entry.icon == star)
        entry.text = "ben"
        entry.submit { _, _, _ in "taken" }
        #expect(entry.problem == "taken" && !entry.isFinished)
        var saves = 0
        entry.text = "Adah"
        entry.submit { _, _, _ in saves += 1; return nil }
        entry.submit { _, _, _ in saves += 1; return nil }
        #expect(entry.isFinished && saves == 1, "a second report of Return does nothing")
    }

    @Test func onlyAnItemThatWasChangedIsSaved() throws {
        var list = SeriesList(name: "People", items: ["Ada"])
        let age = try list.addProperty("Age")
        try list.setValue("34", of: age.id, for: "Ada")
        let request = ItemPopupRequest(0, in: list), entry = ItemEntry(request)
        #expect(!entry.hasChanges(from: request))
        func changed(_ change: (inout ItemEntry) -> Void) -> Bool {
            var copy = entry
            change(&copy)
            return copy.hasChanges(from: request)
        }
        #expect(!changed { $0.values[age.id] = " 34 "; $0.text = "Ada " }, "spaces are no change")
        #expect(changed { $0.values[age.id] = "" } && changed { $0.values[age.id] = "35" })
        #expect(changed { $0.text = "" } && changed { $0.icon = star })
    }
}
