// Tests reading cards from a photo of a book: the edge of the facing page beside
// them, a short text beside a high drawing, and one mark that was read wrong.

import Foundation
import Testing
@testable import PencilMarks

struct FacingPageImportTests {
    /// Two cards one under another, each with a drawing and the name under it on the left and the
    /// rest on the right. The second has one line of text, which starts beside the drawing's middle.
    private static func page(height: String = "5'2\"") -> [ImportTextBox] {
        [
            box("GUESTS", 0.04, 0.02, 0.15), box("DORA PLUM", 0.09, 0.19, 0.18),
            box("Dora feeds the hens each day,", 0.35, 0.08, 0.5), box("and then the ducks.", 0.35, 0.11, 0.3),
            box("\(height) • RIGHT-HANDED • RED HAIR • LIBRA", 0.35, 0.2, 0.5),
            box("COUNT FERN", 0.08, 0.43, 0.19), box("He naps.", 0.35, 0.36, 0.2),
            box("5'10\" • LEFT-HANDED • BALD • ARIES", 0.35, 0.42, 0.44)
        ]
    }

    /// What shows of the page on the right.
    private static let scraps = [box("rot", 0.965, 0.04, 0.035), box("TO", 0.975, 0.3, 0.025), box("gu", 0.976, 0.33, 0.024), box("WE", 0.965, 0.42, 0.035)]

    private static func box(_ text: String, _ x: Double, _ y: Double, _ width: Double) -> ImportTextBox {
        ImportTextBox(text: text, x: x, y: y, width: width, height: 0.018)
    }

    private func values(_ found: CategoryImport, _ item: Int) -> [String] {
        found.columns.map { found.items[item].values[$0.id] ?? "" }
    }

    @Test(arguments: [false, true])
    func scrapsOfTheFacingPageAreNoItem(isOnLeft: Bool) throws {
        var page = Self.page() + Self.scraps
        if isOnLeft { page = Self.page().map { Self.box($0.text, $0.x + 0.05, $0.y, $0.width) } + Self.scraps.map { Self.box($0.text, 0, $0.y, $0.width) } }
        let found = CategoryImport(try #require(PageCards(page)), lists: [])
        #expect(found.category == "Guests" && found.questions.isEmpty)
        #expect(found.items.map(\.name) == ["Dora Plum", "Count Fern"])
        #expect(found.items.map(\.notes) == ["Dora feeds the hens each day, and then the ducks.", "He naps."])
        #expect(values(found, 0) == ["5'2\"", "Right-handed", "Red", "Libra"] && values(found, 1) == ["5'10\"", "Left-handed", "Bald", "Aries"])
    }

    @Test func namesAtTheEdgeOfAPhotoAreKept() throws {
        let page = Self.page().map { Self.box($0.text, max($0.x - 0.08, 0), $0.y, $0.width) }
        #expect(try #require(PageCards(page)).cards.map(\.name.text) == ["DORA PLUM", "COUNT FERN"])
    }

    @Test func aDrawingHigherThanItsTextIsCutOutWhole() throws {
        let cards = try #require(PageCards(Self.page())).cards
        let area = try #require(cards[1].drawingArea)
        #expect(area.minY < 0.3, "it starts well over the only line of text")
        #expect(area.minY >= 0.218, "and under the card above")
    }

    @Test(arguments: [("5'21", "5'2\""), ("5'44", "5'4\""), ("5'10", "5'10\""), ("5'11\"", "5'11\""), ("5'2\"", "5'2\"")])
    func aMarkReadAsADigitIsNoInch(printed: String, height: String) {
        #expect(CardWords.meaning(of: printed)?.value == height)
    }

    @Test func onlyTheValueThatIsReadInTwoWaysIsAsked() throws {
        func found(_ height: String, other: String) throws -> CategoryImport {
            var page = Self.page(height: height)
            let line = try #require(page.firstIndex { $0.text.hasPrefix(height) })
            page[line].compare(with: Self.page(height: other))
            #expect(page[line].isUnclear)
            return CategoryImport(try #require(PageCards(page)), lists: [])
        }
        #expect(try found("5'21", other: "5'2\"").questions.isEmpty, "both are the same height")
        let asked = try found("5'3\"", other: "5'8\"")
        let column = try #require(asked.columns.first { $0.name == "Height" })
        #expect(asked.questions.map(\.subject) == [.value(asked.items[0].id, column.id)])
    }

    @Test func namesOfPeopleAreNotAskedUnderAnyHeading() throws {
        var page = try #require(PageCards(Self.page()))
        page.markUnknownWords { $0 != "PLUM" }
        #expect(!page.cards.contains { $0.name.isUnclear })
    }
}
