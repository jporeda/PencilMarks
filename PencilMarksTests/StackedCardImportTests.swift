// Tests reading a page whose cards have everything one under another: the
// drawing, the name, the values and the sentences.

import Foundation
import Testing
@testable import PencilMarks

struct StackedCardImportTests {
    /// Three cards, two side by side and one below, with the lines in the
    /// middle. The names have large letters, the values small ones.
    private static func page(names: [[String]] = [["THE BOAT SHED"], ["THE HERB GARDEN"], ["THE MUSIC ROOM"]],
                             values: [String?] = ["INDOORS", "OUTDOORS", "INDOORS"]) -> [ImportTextBox] {
        let places = [(middle: 0.27, y: 0.3), (middle: 0.73, y: 0.305), (middle: 0.27, y: 0.7)]
        let notes = [["Ropes hang from every", "beam."], ["Bees like it here."], ["The piano is out of tune."]]
        func box(_ text: String, _ middle: Double, _ y: Double, letter: Double, height: Double) -> ImportTextBox {
            let width = Double(text.count) * letter
            return ImportTextBox(text: text, x: middle - width / 2, y: y, width: width, height: height)
        }
        var boxes = [box("LOCATIONS", 0.5, 0.05, letter: 0.03, height: 0.03)]
        for (index, place) in places.enumerated() {
            for (line, name) in names[index].enumerated() {
                boxes.append(box(name, place.middle, place.y + Double(line) * 0.024, letter: 0.016, height: 0.02))
            }
            let under = place.y + Double(max(names[index].count, 1)) * 0.024
            if let value = values[index] { boxes.append(box(value, place.middle, under, letter: 0.01, height: 0.014)) }
            for (line, note) in notes[index].enumerated() {
                boxes.append(box(note, place.middle, under + 0.022 + Double(line) * 0.018, letter: 0.012, height: 0.014))
            }
        }
        return boxes
    }

    private func values(_ found: CategoryImport, _ item: Int) -> [String] {
        found.columns.map { found.items[item].values[$0.id] ?? "" }
    }

    @Test func valuesBetweenTheNameAndTheSentencesAreRead() throws {
        let page = try #require(PageCards(Self.page()))
        for (card, name) in zip(page.cards, [(middle: 0.27, y: 0.3), (middle: 0.73, y: 0.305), (middle: 0.27, y: 0.7)]) {
            let drawing = try #require(card.drawingArea)
            #expect(abs(drawing.maxY - name.y) < 0.001 && drawing.maxY - drawing.minY > 0.05, "over the name")
            #expect(abs((drawing.minX + drawing.maxX) / 2 - name.middle) < 0.001)
        }
        let found = CategoryImport(page, lists: [])
        #expect(found.category == "Location" && found.questions.isEmpty && found.problem == nil)
        #expect(found.items.map(\.name) == ["The Boat Shed", "The Herb Garden", "The Music Room"])
        #expect(found.items.map(\.notes) == ["Ropes hang from every beam.", "Bees like it here.", "The piano is out of tune."])
        #expect(found.columns.map(\.name) == ["Indoors or outdoors"])
        #expect((0..<3).map { values(found, $0) } == [["Indoors"], ["Outdoors"], ["Indoors"]])
    }

    @Test func aNameOfTwoLinesKeepsBoth() throws {
        let page = try #require(PageCards(Self.page(names: [["THE OLD WOODEN", "BOAT SHED"], ["THE HERB GARDEN"], ["THE MUSIC ROOM"]])))
        let found = CategoryImport(page, lists: [])
        #expect(found.items.map(\.name) == ["The Old Wooden Boat Shed", "The Herb Garden", "The Music Room"])
        #expect(values(found, 0) == ["Indoors"] && found.questions.isEmpty)
    }

    @Test func valuesWhoseWordsSayNothingAreToldByTheirSmallLetters() throws {
        let page = try #require(PageCards(Self.page(values: ["QUIET", "LOUD", "DUSTY"])))
        #expect(page.cards.map(\.name.text) == ["THE BOAT SHED", "THE HERB GARDEN", "THE MUSIC ROOM"])
        #expect(page.cards.map { $0.values.map(\.text) } == [["QUIET"], ["LOUD"], ["DUSTY"]])
    }

    @Test(arguments: [["THE BOAT SHED"], ["THE OLD WOODEN", "BOAT SHED"]])
    func aValueThatCouldNotBeReadIsAskedAndNotTakenFromTheName(name: [String]) throws {
        let page = try #require(PageCards(Self.page(names: [name, ["THE HERB GARDEN"], ["THE MUSIC ROOM"]], values: [nil, "OUTDOORS", "INDOORS"])))
        let missing = try #require(page.cards[0].missingValues).area, nameArea = page.cards[0].name.area
        #expect(missing.minY >= nameArea.maxY && missing.maxY < nameArea.maxY + 0.04, "its picture is of the place under the name")
        let drawing = try #require(page.cards[0].drawingArea)
        #expect(abs(drawing.maxY - nameArea.minY) < 0.001 && drawing.maxY - drawing.minY > 0.05, "its drawing is over the name too")
        let found = CategoryImport(page, lists: [])
        #expect(found.items[0].name == CardWords.name(name.joined(separator: " ")))
        #expect(found.questions.map(\.subject) == [.value(found.items[0].id, found.columns[0].id)])
    }

    /// With dots only the last card: its line of values can't be taken for the heading's.
    @Test(arguments: [(["INDOORS", "OUTDOORS", "INDOORS"], 0), (["INDOORS", "OUTDOORS", "INDOORS"], 1), (["INDOORS", "OUTDOORS", "INDOORS"], 2),
                      (["INDOORS • QUIET MOODS", "OUTDOORS • LOUD MOODS", "INDOORS • LOUD MOODS"], 2)])
    func aNameThatCouldNotBeReadIsAskedAndItsCardIsKept(lines: [String], unread: Int) throws {
        var names = [["THE BOAT SHED"], ["THE HERB GARDEN"], ["THE MUSIC ROOM"]]
        names[unread] = []
        let page = try #require(PageCards(Self.page(names: names, values: lines)))
        let whole = try #require(PageCards(Self.page(values: lines)))
        #expect(page.cards.map(\.notes) == whole.cards.map(\.notes))
        #expect(page.cards.map { $0.values.map(\.text) } == whole.cards.map { $0.values.map(\.text) })
        #expect(page.cards[unread].drawingArea != nil)
        let found = CategoryImport(page, lists: [])
        #expect(found.items[unread].name.isEmpty)
        #expect(found.questions.map(\.subject) == [.item(found.items[unread].id)])
    }

    @Test func severalValuesUnderTheNameHaveDotsBetweenThem() throws {
        let page = try #require(PageCards(Self.page(values: ["INDOORS • QUIET MOODS", "OUTDOORS • LOUD MOODS", "INDOORS • LOUD MOODS"])))
        let found = CategoryImport(page, lists: [])
        #expect(found.items.map(\.name) == ["The Boat Shed", "The Herb Garden", "The Music Room"] && found.questions.isEmpty)
        #expect(found.columns.map(\.name) == ["Indoors or outdoors", "Moods"])
        #expect((0..<3).map { values(found, $0) } == [["Indoors", "Quiet"], ["Outdoors", "Loud"], ["Indoors", "Loud"]])
    }

    @Test func aTitleOfTwoLinesOverCluesIsNoCard() {
        func box(_ text: String, _ y: Double) -> ImportTextBox { ImportTextBox(text: text, x: 0.1, y: y, width: 0.5, height: 0.02) }
        #expect(PageCards([box("THE LOST KITE", 0.1), box("LEVEL: HARD", 0.124), box("Ada likes tea.", 0.16), box("Ben does not.", 0.185)]) == nil)
    }
}
