// Tests for the rules behind the puzzle's pages (which clues are listed,
// what the matches table says), and that the pages lay out at awkward sizes
// with names in full.

import Foundation
import SwiftData
import SwiftUI
import Testing
import UIKit
@testable import PencilMarks

struct NumberedClueTests {
    private let clues = [Clue(text: "a", isDone: true), Clue(text: "b"), Clue(text: "c", isHighlighted: true)]

    @Test func cluesKeepTheirNumbersWhenOthersAreHidden() {
        #expect(NumberedClue.list(clues).map(\.number) == [1, 2, 3])
        #expect(NumberedClue.list(clues, hidingDone: true).map(\.number) == [2, 3])
        #expect(NumberedClue.list(clues, onlyIDs: [clues[2].id, clues[0].id]).map(\.number) == [1, 3])
        #expect(NumberedClue.list(clues, onlyIDs: []).isEmpty)
    }

    @Test func returnAddsTheLineAndKeepsWhatWasTypedSince() {
        func took(_ draft: String, was old: String) -> [String] {
            let (added, rest) = ClueDrafts.taking(draft, was: old)
            return added + ["rest: " + rest]
        }
        #expect(took("Ada", was: "Ad") == ["rest: Ada"])
        #expect(took("Ada\n", was: "Ada") == ["Ada", "rest: "])
        #expect(took("Ada\nBe", was: "Ada") == ["Ada", "rest: Be"], "fast typing after Return isn't lost")
        #expect(took("\n", was: "") == ["rest: "])
        #expect(took("1. One\n2. Two\nmore", was: "") == ["One", "Two more", "rest: "], "a paste")
    }

    @Test func theTitleReadsRightForAnyCount() {
        #expect(NumberedClue.title(count: 0, about: "Hall") == "No clues mention Hall")
        #expect(NumberedClue.title(count: 1, about: "Hall") == "1 clue mentions Hall")
        #expect(NumberedClue.title(count: 2, about: "Hall") == "2 clues mention Hall")
    }
}

struct MatchesListTests {
    private let definition = GridDefinition(categories: [
        PuzzleCategory(name: "People", items: ["Ada", "Ben", "Cy"]),
        PuzzleCategory(name: "Rooms", items: ["Library", "Kitchen", "Attic"]),
        PuzzleCategory(name: "Things", items: ["Map", "Key", "Bell"])
    ])

    private func square(_ a: (Int, Int), _ b: (Int, Int)) -> CellAddress {
        CellAddress(ItemRef(category: a.0, item: a.1), ItemRef(category: b.0, item: b.1))
    }

    private func list(_ matches: [CellAddress], help: HelpSettings = .none) -> MatchesList {
        let marks = Dictionary(uniqueKeysWithValues: matches.map { ($0, CellMark.yes) })
        return MatchesList(definition: definition,
                           evaluation: GridInference.evaluate(definition: definition, marks: marks, help: help))
    }

    @Test func theSentenceNeverSaysTheMatchesAreRight() {
        #expect(list([]).sentence == "No matches yet. They show here as you mark them.")
        #expect(list([square((0, 0), (1, 0))]).sentence == "1 match, marked by you. The app hasn't checked it.")
        #expect(list([square((0, 0), (1, 0)), square((0, 1), (1, 1))]).sentence
                == "2 matches, marked by you. The app hasn't checked them.")
    }

    @Test func helpsMatchesAreCountedApart() {
        let result = list([square((0, 0), (1, 0)), square((1, 0), (2, 1))], help: HelpSettings(carryMatches: true))
        #expect(result.ownCount == 2)
        #expect(result.helpCount == 1)
        #expect(result.sentence == "2 matches, marked by you. 1 more added by help. The app hasn't checked them.")
    }

    @Test func aMatchIsNotPlacedUntilOnePersonHasBothNames() {
        let roomAndThing = square((1, 0), (2, 1))
        #expect(list([roomAndThing]).notPlaced == [roomAndThing])
        #expect(list([roomAndThing, square((0, 0), (1, 0))]).notPlaced == [roomAndThing], "Ada's thing is still open")
        #expect(list([roomAndThing, square((0, 0), (1, 0)), square((0, 0), (2, 1))]).notPlaced.isEmpty)
        #expect(list([square((0, 0), (1, 0))]).notPlaced.isEmpty)
    }

    @Test func longNamesSplitAtASpace() {
        #expect(TwoLineName.split("Alexandra Montgomery") == "Alexandra\nMontgomery")
        #expect(TwoLineName.split("The Old Garden Room") == "The Old\nGarden Room")
        #expect(TwoLineName.split("Hall") == "Hall")
        #expect(TwoLineName.split("") == "")
    }
}

/// Puts each page on screen at awkward sizes.
@MainActor
struct PuzzlePagesHostedTests {
    private static let longName = "Wwwwwwwwwwwwwwwwwwww"

    /// Keeps every test's store open: a session must not outlive its store.
    private static var stores: [ModelContainer] = []

    private func session(clueCount: Int = 2) throws -> GridPuzzleSession {
        let container = try PuzzleStore.makeContainer(inMemory: true)
        Self.stores.append(container)
        let context = container.mainContext
        let categories = (0..<6).map { category in
            PuzzleCategory(name: "\(category)" + Self.longName.dropFirst(),
                           items: (0..<3).map { "\(category)\($0)" + String(Self.longName.dropFirst(2)) })
        }
        let clues = (0..<clueCount).map { "A clue about \(categories[0].items[$0 % 3]) and \(categories[1].items[0])." }
        let record = try PuzzleStore(context: context)
            .createGridPuzzle(from: PuzzleDraft(title: "Big", categories: categories, clueTexts: clues))
        return try GridPuzzleSession(record: record, context: context)
    }

    private func height(of view: some View, width: CGFloat = 320, size: DynamicTypeSize = .accessibility5) -> CGFloat {
        let host = UIHostingController(rootView: view.dynamicTypeSize(size))
        return host.sizeThatFits(in: CGSize(width: width, height: .greatestFiniteMagnitude)).height
    }

    @Test(arguments: [0, 2])
    func everyPageLaysOutNarrowAtTheLargestText(clueCount: Int) throws {
        let session = try session(clueCount: clueCount)
        if let id = session.clues.first?.id {
            session.setClueNote("A note", id: id)
            session.setClueState(.partlyDone, id: id)
        }
        let id = session.clues.first?.id ?? UUID()
        let item = ItemRef(category: 0, item: 0)
        let pages: [AnyView] = [
            AnyView(HelpPage(session: session, onClose: {})),
            AnyView(AllCluesPage(session: session, onEdit: { _, _ in }, onClose: {})),
            AnyView(AllCluesPage(session: session, tab: .matches, onEdit: { _, _ in }, onClose: {})),
            AnyView(AllCluesPage(session: session, tab: .notes, onEdit: { _, _ in }, onClose: {})),
            AnyView(NamePage(session: session, item: item, backTitle: "All Clues", onEdit: { _ in }, onClose: {}, onRead: {})),
            AnyView(ClueDetailPage(session: session, clueID: id, onClose: {}, onOpenAllClues: { _ in })),
            AnyView(CategoryPage(session: session, category: 0, first: 0, onEdit: { _ in }, onClose: {})),
            AnyView(PuzzleItemBox(session: session, request: PuzzleItemRequest(item: item)) {})
        ]
        for page in pages {
            let window = UIWindow(frame: CGRect(x: 0, y: 0, width: 320, height: 568))
            window.rootViewController = UIHostingController(rootView: page.dynamicTypeSize(.accessibility5))
            window.isHidden = false
            window.layoutIfNeeded()
            #expect(window.rootViewController?.view.bounds.width == 320)
            window.isHidden = true
        }
        #expect(session.clues.count == clueCount, "showing a page changes nothing")
    }

    @Test func aPageNamesItsLongTitleInFull() {
        func frame(_ title: String) -> some View {
            PuzzlePageFrame(title: title, onClose: {}) { EmptyView() }
        }
        for size in [DynamicTypeSize.large, .xxxLarge, .accessibility5] {
            #expect(height(of: frame("Clues of " + Self.longName), size: size)
                    > height(of: frame("W"), size: size) + 20, "the title wraps instead of being cut off")
        }
    }

    /// `ViewThatFits` picks the table by its ideal width, so the table must
    /// not come out wider than that when it is laid out.
    @Test func theMatchesTableKeepsToTheWidthItIsGiven() {
        let definition = GridDefinition(categories: [
            PuzzleCategory(name: "Reader", items: ["Anya", "Alexandra Montgomery", "Della"]),
            PuzzleCategory(name: "Book", items: ["Atlas", "Mystery", "Grandmothers Locketx"]),
            PuzzleCategory(name: "Library card", items: ["Grey", "Green", "Yellow"]),
            PuzzleCategory(name: "Arrived", items: ["noon", "1 pm", "2 pm"])
        ])
        let summary = ResultsSummary(definition: definition, evaluation: GridEvaluation())
        let table = MatchesColumns(summary: summary, usesTwoLines: true, open: { _, _ in }).dynamicTypeSize(.large)
        let host = UIHostingController(rootView: table)
        let ideal = host.sizeThatFits(in: CGSize(width: CGFloat.infinity, height: .infinity)).width
        #expect(ideal > 200)
        #expect(ideal <= 358, "a table for this puzzle fits an iPhone's page")
        #expect(host.sizeThatFits(in: CGSize(width: 358, height: 4000)).width <= 358.5)
    }

    @Test func pastedCluesAreAddedOneByOne() throws {
        let session = try session(clueCount: 0)
        #expect(!CluePaste.add("  \n ", to: session))
        #expect(CluePaste.add("1. First\n2. Second\nstill second", to: session))
        #expect(session.clues.map(\.text) == ["First", "Second still second"])
    }
}
