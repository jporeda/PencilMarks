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
            AnyView(CategoryPage(session: session, category: 0, item: 0, onEdit: { _ in }, onClose: {})),
            AnyView(MatchesPage(session: session, onClose: {})),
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

    /// With more items than fit, the category page opens where the tapped one shows.
    @Test func aCategoryOpensScrolledToTheTappedItem() async throws {
        let session = try session()
        func scrolled(to item: Int?) async throws -> CGFloat {
            let page = CategoryPage(session: session, category: 0, item: item, onEdit: { _ in }, onClose: {})
            let window = UIWindow(frame: CGRect(x: 0, y: 0, width: 320, height: 568))
            window.rootViewController = UIHostingController(rootView: page.dynamicTypeSize(.accessibility5))
            window.isHidden = false
            defer { window.isHidden = true }
            for _ in 0..<20 {
                window.layoutIfNeeded()
                try await Task.sleep(for: .milliseconds(20))
            }
            func scrollView(in view: UIView) -> UIScrollView? {
                (view as? UIScrollView) ?? view.subviews.lazy.compactMap(scrollView).first
            }
            return try #require(window.rootViewController?.view.flatMap(scrollView)).contentOffset.y
        }
        let top = try await scrolled(to: nil), first = try await scrolled(to: 0), last = try await scrolled(to: 2)
        #expect(abs(top) < 1, "without one it opens at its start")
        // A name on many lines has its middle down the page, which scrolls a little even for the first.
        #expect(last > first + 50)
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

    @Test func pastedCluesAreAddedOneByOne() throws {
        let session = try session(clueCount: 0)
        #expect(!CluePaste.add("  \n ", to: session))
        #expect(CluePaste.add("1. First\n2. Second\nstill second", to: session))
        #expect(session.clues.map(\.text) == ["First", "Second still second"])
    }
}
