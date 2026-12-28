// Tests reading a page of cards into a category, and adding it to a series.

import Foundation
import Testing
@testable import PencilMarks

struct CardImportTests {
    /// A page laid out as a book does it, photographed a little askew: a
    /// heading, two cards side by side, one below, with names beside drawings.
    private static func page(heading: String? = "WHERE WERE THEY?", unclear: String? = nil,
                             values: [String] = ["OUTDOORS • QUIET MOODS", "OUTDOORS • LOUD MOODS", "INDOORS • QUIET MOODS"]) -> [ImportTextBox] {
        func box(_ text: String, _ x: Double, _ y: Double, _ width: Double) -> ImportTextBox {
            ImportTextBox(text: text, x: x, y: y, width: width, height: 0.015, isUnclear: text == unclear)
        }
        return [
            box("THE PINE GROVE", 0.66, 0.116, 0.2), box("THE GATE", 0.25, 0.125, 0.18),
            box("People come and go here all", 0.133, 0.174, 0.32), box("day long.", 0.133, 0.194, 0.1),
            box("Birds sing.", 0.538, 0.168, 0.33),
            box(values[0], 0.136, 0.288, 0.27), box(values[1], 0.544, 0.286, 0.28),
            box("THE OLD STONE", 0.453, 0.367, 0.2), box("CELLAR", 0.453, 0.385, 0.09),
            box("It is cold.", 0.333, 0.424, 0.28), box(values[2], 0.331, 0.549, 0.3)
        ] + (heading.map { [box($0, 0.12, 0.07, 0.33)] } ?? [])
    }

    private func found(_ boxes: [ImportTextBox], lists: [SeriesList] = [], target: SeriesList? = nil) throws -> CategoryImport {
        CategoryImport(try #require(PageCards(boxes)), lists: lists, target: target)
    }

    private func values(_ found: CategoryImport, _ item: Int) -> [String] {
        found.columns.map { found.items[item].values[$0.id] ?? "" }
    }

    @Test func aPageOfCardsIsACategoryWithItemsNotesAndValues() throws {
        let found = try found(Self.page())
        #expect(found.category == "Location" && found.questions.isEmpty && found.problem == nil)
        #expect(found.items.map(\.name) == ["The Gate", "The Pine Grove", "The Old Stone Cellar"])
        #expect(found.items.map(\.notes) == ["People come and go here all day long.", "Birds sing.", "It is cold."])
        #expect(found.columns.map(\.name) == ["Indoors or outdoors", "Moods"])
        #expect(values(found, 0) == ["Outdoors", "Quiet"] && values(found, 2) == ["Indoors", "Quiet"])
    }

    @Test func pagesWithoutCardsAreNot() {
        func lines(_ texts: [String]) -> [ImportTextBox] {
            texts.enumerated().map { ImportTextBox(text: $1, x: 0.1, y: Double($0) * 0.05, width: 0.6, height: 0.02) }
        }
        #expect(PageCards(lines(["Ada", "Ben", "Cy"])) == nil)
        #expect(PageCards(lines(["CLUES", "1. Ada likes tea.", "2. Ben does not."])) == nil)
        #expect(PageCards([]) == nil)
    }

    @Test func whatIsUnclearIsAskedWithTheBestGuessFilledIn() throws {
        let found = try found(Self.page(heading: "WHAT IS ALL THIS?", unclear: "THE GATE",
                                        values: ["OUTDOORS • QUIET", "OUTDOORS • LOUD", "INDOORS • QUIET"]))
        #expect(found.questions.map(\.subject) == [.category, .item(found.items[0].id), .column(found.columns[1].id)])
        #expect(found.questions.map { found[$0.subject] } == ["What is all this?", "The Gate", ""])
    }

    @Test func aNameThatCouldNotBeReadIsAskedAndItsCardIsKept() throws {
        for heading in ["WHERE WERE THEY?", "PINE GROVE FARM"] {
            let boxes = Self.page(heading: heading).filter { $0.text != "THE GATE" }
            let found = try found(boxes)
            #expect(found.items.map(\.name) == ["", "The Pine Grove", "The Old Stone Cellar"])
            #expect(found.items[0].notes == "People come and go here all day long." && values(found, 0) == ["Outdoors", "Quiet"])
            #expect(found.questions.contains { $0.subject == .item(found.items[0].id) })
            let page = try #require(PageCards(boxes))
            let unread = try #require(page.cards[0].drawingArea), read = try #require(page.cards[1].drawingArea)
            #expect(abs(unread.minY - read.minY) < 0.02 && abs(unread.minX - 0.133) < 0.001, "its drawing is where the others have theirs")
        }
    }

    @Test func valuesThatCouldNotBeReadAreAskedOneByOne() throws {
        let found = try found(Self.page().filter { $0.text != "OUTDOORS • QUIET MOODS" })
        #expect(found.items.count == 3)
        #expect(found.questions.map(\.subject) == found.columns.map { .value(found.items[0].id, $0.id) })
    }

    @Test func wordsNoOneWritesAreAskedUnlessThePageIsFullOfThem() throws {
        var page = try #require(PageCards(Self.page()))
        page.markUnknownWords { $0 != "GATE" }
        #expect(page.cards.map(\.name.isUnclear) == [true, false, false])
        var other = try #require(PageCards(Self.page()))
        other.markUnknownWords { _ in false }
        #expect(!other.cards.contains { $0.name.isUnclear })
    }

    @Test func aMisspelledValueGoesWhereTheOthersAre() throws {
        let line = "OUTDOOPS • LOUD MOOOS"
        let found = try found(Self.page(unclear: line, values: ["OUTDOORS • QUIET MOODS", line, "INDOORS • QUIET MOODS"]))
        #expect(found.columns.map(\.name) == ["Indoors or outdoors", "Moods"] && values(found, 1) == ["Outdoops", "Loud"])
        #expect(found.questions.map(\.subject) == found.columns.map { .value(found.items[1].id, $0.id) })
    }

    @Test func cardsWithJustADrawingAndANameHaveNoValues() throws {
        func box(_ text: String, _ x: Double, _ y: Double, _ width: Double) -> ImportTextBox {
            ImportTextBox(text: text, x: x, y: y, width: width, height: 0.03)
        }
        let page = try #require(PageCards([
            box("HOW WERE THEY WORKING", 0.03, 0.085, 0.54), box("FEEDING THE", 0.17, 0.28, 0.24), box("DUCKS", 0.17, 0.335, 0.13),
            box("PAINTING", 0.655, 0.42, 0.22), box("A FENCE", 0.655, 0.475, 0.17), box("COUNTING SHEEP", 0.17, 0.55, 0.24)
        ]))
        #expect(page.hasNamesOnly && page.cards.allSatisfy { $0.drawingArea != nil })
        let found = CategoryImport(page, lists: [])
        #expect(found.category == "Working" && found.questions.map(\.subject) == [.category])
        #expect(found.items.map(\.name) == ["Feeding the Ducks", "Painting a Fence", "Counting Sheep"])
        #expect(found.columns.isEmpty && found.items.allSatisfy { $0.notes.isEmpty })
    }

    /// Cards with a drawing and the name under it on the left, the rest on the right, one under another.
    private static func people() -> [ImportTextBox] {
        func box(_ text: String, _ x: Double, _ y: Double, _ width: Double) -> ImportTextBox {
            ImportTextBox(text: text, x: x, y: y, width: width, height: 0.015)
        }
        return [
            box("WHO WAS IN THE OLD BARN?", 0.112, 0.036, 0.6), box("DORA PLUM", 0.147, 0.152, 0.189),
            box("Dora feeds the hens each day.", 0.368, 0.085, 0.5), box("5'2\" • RIGHT-HANDED • RED HAIR •", 0.371, 0.138, 0.49),
            box("LIBRA", 0.371, 0.17, 0.114), box("TIB, THE", 0.165, 0.292, 0.169), box("BARN CAT", 0.149, 0.31, 0.21),
            box("Tib sleeps on the hay.", 0.374, 0.227, 0.5), box("0'10\" • LEFT-PAWED •", 0.377, 0.281, 0.339),
            box("BLACK FUR • ARIES", 0.377, 0.297, 0.3)
        ]
    }

    @Test func namesUnderDrawingsOnTheLeftGoWithTheTextOnTheRight() throws {
        let page = try #require(PageCards(Self.people()))
        let drawing = try #require(page.cards[0].drawingArea)
        #expect(drawing.minX < 0.2 && drawing.maxX < 0.38 && drawing.minY < 0.085 && drawing.maxY > 0.152 && drawing.maxY < 0.16)
        let found = CategoryImport(page, lists: [])
        #expect(found.category == "People" && found.questions.isEmpty)
        #expect(found.items.map(\.name) == ["Dora Plum", "Tib, the Barn Cat"])
        #expect(found.items.map(\.notes) == ["Dora feeds the hens each day.", "Tib sleeps on the hay."])
        #expect(found.columns.map(\.name) == ["Height", "Left- or right-handed", "Hair color", "Star sign"])
        #expect(values(found, 0) == ["5'2\"", "Right-handed", "Red", "Libra"])
        #expect(values(found, 1) == ["0'10\"", "Left-pawed", "Black fur", "Aries"])
    }

    @Test func aNameOnTheLeftThatCouldNotBeReadIsAskedWhereItIs() throws {
        var page = try #require(PageCards(Self.people().filter { $0.text != "DORA PLUM" }))
        #expect(page.cards.count == 2 && page.cards[0].name.isUnclear && page.cards[0].name.area.maxX < 0.37)
        page.markUnknownWords { $0 != "TIB" }
        #expect(!page.cards[1].name.isUnclear, "people have names no dictionary has")
    }

    @Test func aLastWordReadWrongInTwoCardsIsStillTheClearOne() throws {
        var page = try #require(PageCards(Self.page(values: ["OUTDOORS • QUIET MOODS", "OUTDOORS • LOUD MOOBS", "INDOORS • QUIET MOOBS."])))
        page.markUnknownWords { $0 != "MOOBS" }
        let found = CategoryImport(page, lists: [])
        #expect(found.columns.map(\.name) == ["Indoors or outdoors", "Moods"])
        #expect((0..<3).map { values(found, $0)[1] } == ["Quiet", "Loud", "Quiet"])
    }

    @Test func aLineReadInTwoWaysIsNotTheSame() {
        let line = ImportTextBox(text: "THE GATE", x: 0.2, y: 0.1, width: 0.2, height: 0.02)
        func other(_ text: String, x: Double = 0.2) -> ImportTextBox { ImportTextBox(text: text, x: x, y: 0.101, width: 0.09, height: 0.02) }
        #expect(line.isReadTheSame(in: [other("GATE", x: 0.31), other("The")]))
        #expect(!line.isReadTheSame(in: [other("THE"), other("CATE", x: 0.31)]) && !line.isReadTheSame(in: []))
    }

    @Test func valuesNamedLaterAreAllAddedUnderANameThatIsFree() throws {
        var list = SeriesList(name: "Location")
        try list.addProperty("Value 1")
        var found = try found(Self.page(values: ["OUTDOORS • QUIET", "OUTDOORS • LOUD", "INDOORS • QUIET"]), lists: [list])
        let column = try #require(found.columns.last?.id)
        #expect(found.questions.map(\.subject) == [.column(column)])
        found[.column(column)] = found.laterName(for: column, in: [list])
        try CategoryImportPlan(found, into: list).apply(to: &list)
        let later = try #require(list.properties.first { $0.name == "Value 2" })
        #expect(list.items.map { list.value(of: later.id, for: $0) } == ["Quiet", "Loud", "Quiet"])
        try list.renameProperty(later.id, to: "Mood")
        #expect(list.value(of: later.id, for: "The Gate") == "Quiet")
    }

    @Test func aThingLeftOutTakesItsQuestionsWithIt() throws {
        var found = try found(Self.page(unclear: "OUTDOORS • QUIET MOODS"))
        #expect(found.questions.count == 2, "one for each value on the line")
        found.leaveOut(.item(found.items[0].id))
        #expect(found.questions.isEmpty && found.items.count == 2)
    }

    @Test func aCategoryOfTheSameKindTakesTheItems() throws {
        let rooms = SeriesList(name: "Rooms"), people = SeriesList(name: "People")
        #expect(try found(Self.page(), lists: [people, rooms]).category == "Rooms")
        #expect(try found(Self.page(), lists: [people]).category == "Location")
        #expect(try found(Self.page(), lists: [rooms, SeriesList(name: "Places")]).category == "Location", "it can't choose between two")
        #expect(try found(Self.page(), target: people).category == "People")
    }

    @Test(arguments: [("GREEN EYES", "Eye color", "Green"), ("LIGHT BROWN HAIR", "Hair color", "Light brown"),
                      ("5'11\"", "Height", "5'11\""), ("6'2*", "Height", "6'2\""), ("6'O\"", "Height", "6'0\""), ("5’ 1I”", "Height", "5'11\""),
                      ("LEFT-HANDED", "Left- or right-handed", "Left-handed"),
                      ("MEDIUM-WEIGHT", "Weight", "Medium"), ("MADE OF GLASS", "Made of", "Glass"), ("LEO", "Star sign", "Leo"),
                      ("RIGHT-PAWED", "Left- or right-handed", "Right-pawed"), ("GRAY FUR", "Hair color", "Gray fur")])
    func valuesThatNameThemselves(text: String, property: String, value: String) throws {
        let meaning = try #require(CardWords.meaning(of: text))
        #expect(meaning.property == property && meaning.value == value)
    }

    @Test(arguments: [("THE WHITE SAND BEACH", "The White Sand Beach"), ("HOUSE OF CARDS", "House of Cards"),
                      ("O'NEIL-SMITH", "O'Neil-Smith"), ("McDonald", "McDonald")])
    func namesInCapitalsAreWrittenAsNames(text: String, name: String) { #expect(CardWords.name(text) == name) }

    @Test func addingFillsInWhatIsMissingAndAsksAboutTheRest() throws {
        var list = SeriesList(name: "Location", items: ["The Gate", "The Pine Groove"])
        let mood = try list.addProperty("Moods")
        try list.setValue("Grim", of: mood.id, for: "The Gate")
        try list.setValue("Loud", of: mood.id, for: "The Pine Groove")
        let source = try found(Self.page(), lists: [list])
        var plan = CategoryImportPlan(source, into: list)
        #expect(plan.names.conflicts.map(\.existing) == ["The Pine Groove"] && plan.names.new == ["The Old Stone Cellar"])
        #expect(plan.values.map(\.old) == ["Grim"], "the same value is no conflict")

        // Nothing is chosen for the person, and nothing is added until they choose.
        #expect(plan.names.conflicts.map(\.choice) == [nil] && plan.values.map(\.replaces) == [nil] && plan.openCount == 2)
        var untouched = list
        #expect(throws: ImportChoiceProblem.notChosen) { try plan.apply(to: &untouched) }
        #expect(untouched == list)

        var kept = list
        plan.values[0].replaces = false
        plan.names.conflicts[0].choice = .keep
        #expect(plan.openCount == 0)
        try plan.apply(to: &kept)
        #expect(kept.items == ["The Gate", "The Pine Groove", "The Old Stone Cellar"])
        #expect(kept.value(of: mood.id, for: "The Gate") == "Grim")
        let notes = try #require(kept.properties.first { $0.name == "Notes" })
        #expect(kept.value(of: notes.id, for: "The Pine Groove") == "Birds sing.")

        plan.values[0].replaces = true
        plan.names.conflicts[0].choice = .change
        try plan.apply(to: &list)
        #expect(list.items.prefix(2) == ["The Gate", "The Pine Grove"])
        #expect(list.value(of: mood.id, for: "The Gate") == "Quiet" && list.value(of: mood.id, for: "The Pine Grove") == "Loud")
    }

    @Test func aDrawingIsSavedWithTheItem() throws {
        var source = CategoryImport(names: ["The Gate"], category: "Location")
        source.items[0].drawing = Data([1, 2, 3])
        var list = SeriesList(name: "Location")
        try CategoryImportPlan(source, into: list).apply(to: &list)
        let saved = try JSONDecoder().decode(SeriesList.self, from: JSONEncoder().encode(list))
        #expect(saved.icon(for: "The Gate").picture == Data([1, 2, 3]) && !saved.icon(for: "The Gate").isLetter)
    }

    @Test @MainActor func severalPagesAreCheckedOneHeadingAtATime() async throws {
        let first = try #require(PageCards(Self.page())), more = try #require(PageCards(Self.page(heading: nil)))
        let other = try #require(PageCards(Self.page(heading: "WHO WAS THERE?")))
        let model = ImportModel(reader: { _, _ in ImportReadResult(text: "Some text", cards: [first, more, other]) })
        model.readsCards = true
        await model.start { .pictures([]) }.value
        #expect(model.step == .checkingCards(0) && model.pages.map(\.cards.count) == [6, 3])
        #expect(model.checkNextCards() && model.step == .checkingCards(1) && !model.checkNextCards())
    }
}
