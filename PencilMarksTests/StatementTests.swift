// Tests statements: how they are read from a page or typed, that they follow
// the clues, how they are marked, and that they are kept, exported and found.

import Foundation
import SwiftData
import Testing
@testable import PencilMarks

struct StatementTextTests {
    static let page = """
    STATEMENTS
    (Remember: one of them made it up.)
    Aunt Clover: Ben never had the Rope.
    Old Mr. Fig: I will tell you this: whoever was in
    the Attic took the Bell.
    Cy: Ada was late.
    """
    static let read = ["Statement: Aunt Clover: Ben never had the Rope.",
                       "Statement: Old Mr. Fig: I will tell you this: whoever was in the Attic took the Bell.",
                       "Statement: Cy: Ada was late."]

    @Test func aPageOfStatementsIsReadByWhoSaysThem() {
        #expect(PageContents.found(in: Self.page) == .statements)
        #expect(ImportDraftBuilder.draft(from: Self.page).clueTexts == Self.read)
        #expect(ClueTextParser.clues(from: Self.page) == Self.read, "pasted too")
        let parts = PageParts(Self.page, as: .statements)
        #expect(ClueSplit.found(inStatements: parts.statements) == .names)
        #expect(ClueSplit.names.linesLeftOut(of: parts.statements) == ["(Remember: one of them made it up.)"])
    }

    @Test func aPageOfBothHasTheStatementsLast() {
        let clues = "The Late Supper\nCLUES\n1. Ada came.\n2. Ben left\nearly."
        let both = clues + "\n" + Self.page
        #expect(PageContents.found(in: both) == .both)
        let draft = ImportDraftBuilder.draft(from: both)
        #expect(draft.title == "The Late Supper" && draft.clueTexts == ["Ada came.", "Ben left early."] + Self.read)
        let turned = Self.page + "\nCLUES\n1. Ada came.\n2. Ben left early."
        #expect(ImportDraftBuilder.draft(from: turned).clueTexts == ["Ada came.", "Ben left early."] + Self.read)
    }

    @Test func aPageWithoutAHeadingGoesByItsNames() {
        let names = "Aunt Clover: Ben left.\nCy: I sang."
        #expect(PageContents.found(in: names) == .statements)
        #expect(PageContents.found(in: "1. Cy: I sang.\n2. Ben: I left.") == .clues)
        #expect(PageContents.found(in: "Ada came.\nthe clock said: nine.\nBen left.") == .clues)
        #expect(ImportDraftBuilder.draft(from: names, as: .clues).clueTexts == ["Aunt Clover: Ben left.", "Cy: I sang."], "the person can say so")
        #expect(ImportDraftBuilder.draft(from: "Ada came.\nBen left.", as: .statements).clueTexts == ["Statement: Ada came.", "Statement: Ben left."])
    }

    @Test func onlyOneKindIsWhatIsUnderItsHeadingOrAllThereIs() {
        let turned = Self.page + "\nCLUES\n1. Ada came.\n2. Ben left."
        #expect(ImportDraftBuilder.draft(from: turned, as: .clues).clueTexts == ["Ada came.", "Ben left."])
        #expect(ImportDraftBuilder.draft(from: turned, as: .statements).clueTexts == Self.read)
        #expect(ImportDraftBuilder.draft(from: Self.page, as: .clues, split: .names).clueTexts == Self.read.compactMap(Clue.statementWords(of:)),
                "the heading was wrong, says the person")
        #expect(ImportTextCleaner.clean("Ben and | left, | think. | A | B") == "Ben and I left, I think. | A | B")
    }

    @Test func aTypedStatementStartsWithTheWord() {
        #expect(ClueTextParser.clues(from: "1. Ada came.\n2. Ben left\nearly.\nStatement: Cy: I sang.")
            == ["Ada came.", "Ben left early.", "Statement: Cy: I sang."])
        #expect(ClueDrafts.newClues(from: "Cy: I sang.", kind: .statement) == ["Statement: Cy: I sang."])
        #expect(ClueDrafts.newClues(from: "statement: Cy: I sang.", kind: .statement) == ["Statement: Cy: I sang."])
        #expect(ClueDrafts.taking("Ada\n", was: "Ada", kind: .statement).added == ["Statement: Ada"])
        #expect(Clue(line: "The statement: false.").kind == .clue && Clue(line: "Statement:").kind == .clue)
        var form = SetupForm(draft: .blank())
        form.addClues(["Ada came."] + StatementTextTests.read)
        #expect(form.draft.clueTexts == ["Ada came."] + StatementTextTests.read)
        #expect(ClueCount.words(form.draft.clueTexts) == "1 clue and 3 statements")
        #expect(ClueCount.words([]) == "0 clues" && ClueCount.words(["Statement: x"]) == "1 statement")
    }

    @Test @MainActor func theImporterSaysWhatItFoundAndLetsItBeChanged() async {
        let model = ImportModel(reader: { _, _ in ImportReadResult(text: "1. Ada came.\n2. Ben left.\n" + Self.page) })
        await model.start { .pictures([]) }.value
        #expect(model.contents == .both && model.clueCount == 2 && model.statementCount == 3)
        #expect(model.linesLeftOut == .init(statements: ["(Remember: one of them made it up.)"]))
        #expect(ClueSplitWording.found(model.clueCount, statements: model.statementCount, leftOut: model.linesLeftOut)
            == "Clues found: 2. Statements found: 3. “(Remember: one of them made it up.)” before the first statement is not used.")
        #expect(ClueSplitWording.found(1, leftOut: .init(clues: ["a", "b"])) == "Clues found: 1. 2 lines before the first clue are not used.")
        #expect(ClueSplitWording.found(1, statements: 1, leftOut: .init(clues: ["a"], statements: ["b"])).hasSuffix("1. 2 lines are not used."))
        model.contents = .clues
        #expect(model.statementCount == nil && model.draft.clueTexts == ["Ada came.", "Ben left."], "without what is under the other heading")
        model.contents = .statements
        #expect(model.clueCount == nil && model.draft.clueTexts == Self.read)

        let plain = ImportModel(reader: { _, _ in ImportReadResult(text: "Ada came.\nBen left.") })
        plain.wantsStatements = true
        await plain.start { .pictures([]) }.value
        #expect(plain.draft.clueTexts == ["Statement: Ada came.", "Statement: Ben left."])
    }

    @Test func theGuidedImportTakesClueAndStatementPagesInAnyOrder() {
        var clues = GuidedClues()
        clues.take(Self.page)
        clues.take("1. Ada came.\n2. Ben left.")
        #expect(clues.texts == ["Ada came.", "Ben left."] + Self.read)
        clues.setClue(at: 2, to: "Aunt Clover: Ben had the Rope.")
        #expect(clues.texts[2] == "Statement: Aunt Clover: Ben had the Rope." && clues.texts.count == 5)
        clues.take("3. Cy sang.")
        #expect(clues.texts.count == 6)
        let read = GuidedRead(text: "Aunt Clover: Ben left.\nCy: I sang.")
        #expect(read.kind(lists: []) == .clues(lineCount: 2))
        clues.take(read.text)
        #expect(clues.texts.suffix(2) == ["Statement: Aunt Clover: Ben left.", "Statement: Cy: I sang."])
    }
}

@MainActor
struct StatementStorageTests {
    private let container: ModelContainer
    private let record: PuzzleRecord
    private var store: PuzzleStore { PuzzleStore(context: container.mainContext) }

    /// Two clues and three statements, given mixed.
    init() throws {
        container = try PuzzleStore.makeContainer(inMemory: true)
        var draft = SamplePuzzle.draft
        draft.clueTexts = ["Statement: Cy: I sang.", "Ada came.", "Statement: Ben: I left.", "Ben left.", "Statement: Ada: So did I."]
        record = try PuzzleStore(context: container.mainContext).createGridPuzzle(from: draft)
    }

    private func open() throws -> GridPuzzleSession { try GridPuzzleSession(record: record, context: container.mainContext) }
    private func texts(_ session: GridPuzzleSession) -> [String] { session.clues.map(\.shownText) }

    @Test func statementsFollowTheCluesHoweverTheyAreAdded() throws {
        let session = try open()
        #expect(texts(session) == ["Ada came.", "Ben left.", "Statement: Cy: I sang.", "Statement: Ben: I left.", "Statement: Ada: So did I."])
        #expect(session.number(of: session.clues[2].id) == 3)
        session.addClues(["Cy waved.", "Statement: Cy: I waved."])
        #expect(session.clues.map(\.kind) == [.clue, .clue, .clue, .statement, .statement, .statement, .statement])
        #expect(session.clues[2].text == "Cy waved." && session.clues[6].text == "Cy: I waved.")
        #expect(texts(try open()) == texts(session))
    }

    @Test func aStatementIsMarkedAndNeverHiddenOrPassedOver() throws {
        let session = try open()
        let first = session.clues[2].id
        session.setClueState(.done, id: session.clues[0].id)
        session.setClueState(.done, id: session.clues[1].id)
        #expect(session.place.clueID == first, "after the last clue comes the first statement")
        for truth in [StatementTruth.isTrue, .isFalse] {
            session.setTruth(truth, id: first)
            #expect(session.place.clueID == first && session.status?.text == "Statement 3 is \(truth.word.lowercased()).")
        }
        session.setClueState(.done, id: first)
        #expect(session.clues[2].stateWord == "False" && session.doneClueCount == 2)
        #expect(NumberedClue.list(session.clues, hidingDone: true).map(\.number) == [3, 4, 5])
        session.stepClue(by: 1)
        session.stepClue(by: -1)
        #expect(session.place.clueID == first)
        #expect(try open().clues[2].truth == .isFalse)
        session.setTruth(.isTrue, id: session.clues[0].id)
        #expect(session.clues[0].kind == .clue, "a clue isn't true or false")
    }

    @Test func restartTakesTheMarksAwayAndUndoBringsThemBack() throws {
        let session = try open()
        session.setTruth(.isFalse, id: session.clues[2].id)
        session.restart()
        #expect(session.clues[2].truth == .notMarked)
        session.undo()
        #expect(session.clues.map(\.truth) == [nil, nil, .isFalse, .notMarked, .notMarked])
    }

    @Test func theyMoveOnlyAmongThemselvesAndComeBackWhereTheyWere() throws {
        let session = try open()
        let ids = session.clues.map(\.id)
        #expect(!session.canMove(ids[1], by: 1) && !session.canMove(ids[2], by: -1) && session.canMove(ids[2], by: 1) && !session.canMove(ids[4], by: 1))
        session.moveClues(fromOffsets: [4], toOffset: 0)
        #expect(session.clues.map(\.id) == [ids[0], ids[1], ids[4], ids[2], ids[3]])
        session.deleteClue(id: ids[2])
        #expect(session.status?.text == "Statement 4 deleted.")
        session.bringBackClue()
        #expect(session.clues.map(\.id) == [ids[0], ids[1], ids[4], ids[2], ids[3]] && session.status?.text == "Statement 4 is back.")
        session.setClueText("Statement: Cy: I hummed.", id: ids[2])
        #expect(session.clues[3].text == "Cy: I hummed.")
    }

    /// A version of the app that doesn't know statements reads and writes only the clues.
    @Test func theyHaveAFieldOfTheirOwn() throws {
        let clues = try JSONDecoder().decode([Clue].self, from: record.cluesData)
        #expect(clues.map(\.text) == ["Ada came.", "Ben left."])
        let before = record.statementsData
        let session = try open()
        session.setClueState(.done, id: session.clues[0].id)
        #expect(record.statementsData == before && before != nil)
        let unchanged = record.cluesData
        session.setTruth(.isTrue, id: session.clues[2].id)
        #expect(record.cluesData == unchanged && record.statementsData != before)
        for id in session.clues.filter({ $0.kind == .statement }).map(\.id) { session.deleteClue(id: id) }
        #expect(record.statementsData == nil)
    }

    @Test func whatAnotherDeviceMarkedIsShown() throws {
        let session = try open()
        var list = session.clues
        list[2].truth = .isTrue
        try record.setClues(list)
        session.takeChangesFromOtherDevices()
        #expect(session.clues[2].truth == .isTrue)
    }

    @Test func anExportBringsThemBackWithTheirMarks() async throws {
        let session = try open()
        session.setTruth(.isFalse, id: session.clues[3].id)
        session.setClueNote("Hm", id: session.clues[3].id)
        let files = try await store.export(.randomPuzzles)
        let other = try PuzzleStore.makeContainer(inMemory: true), otherStore = PuzzleStore(context: other.mainContext)
        try otherStore.save(try await otherStore.plan(for: files))
        let saved = try #require(try other.mainContext.fetch(FetchDescriptor<PuzzleRecord>()).first)
        let back = try GridPuzzleSession(record: saved, context: other.mainContext)
        #expect(texts(back) == texts(session) && back.clues.map(\.truth) == session.clues.map(\.truth))
        #expect(back.clues[3].note == "Hm")
    }

    @Test func searchFindsThemByNumber() async throws {
        let found = try await store.searchIndex().find(SearchQuery(text: "hummed so did"))
        #expect(found.puzzles.isEmpty)
        let one = try await store.searchIndex().find(SearchQuery(text: "so did"))
        #expect(one.puzzles.first?.reasonLine?.text == "Statement 5: Ada: So did I.")
    }

    @Test func aNamesPageCountsBoth() {
        let clue = Clue(text: "a"), statement = Clue(text: "b", truth: .notMarked)
        #expect(NumberedClue.title(of: [clue], about: "Hall") == "1 clue mentions Hall")
        #expect(NumberedClue.title(of: [statement], about: "Hall") == "1 statement mentions Hall")
        #expect(NumberedClue.title(of: [clue, clue, statement], about: "Hall") == "2 clues and 1 statement mention Hall")
    }
}
