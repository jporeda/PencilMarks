// Tests that what is changed about an item in a puzzle stays in that puzzle:
// its series, and the series' other puzzles, keep their own.

import Foundation
import SwiftData
import Testing
@testable import PencilMarks

@MainActor
struct PuzzleItemEditsTests {
    private let container: ModelContainer
    private let store: PuzzleStore
    private let series: SeriesRecord
    private let record: PuzzleRecord
    private let age: ItemProperty, eyes: ItemProperty
    private let star = ItemIcon(symbol: "star.fill", color: .purple)
    private let ada = ItemRef(category: 0, item: 0)

    init() throws {
        container = try PuzzleStore.makeContainer(inMemory: true)
        store = PuzzleStore(context: container.mainContext)
        series = try store.createSeries(named: "Manor")
        record = try store.createGridPuzzle(from: Self.draft, in: series)
        var edited = try series.series()
        var people = edited.lists[0]
        let age = try people.addProperty("Age"), eyes = try people.addProperty("Eye color")
        try people.setValue("34", of: age.id, for: "Ada")
        try people.setValue("Green", of: eyes.id, for: "Ada")
        try edited.editList(people.id) { $0 = people }
        (self.age, self.eyes) = (age, eyes)
        try store.updateSeries(series, to: edited)
    }

    private static let draft = PuzzleDraft(title: "Night", categories: [
        PuzzleCategory(name: "People", items: ["Ada", "Ben", "Cy"]),
        PuzzleCategory(name: "Rooms", items: ["Hall", "Attic", "Cellar"]),
        PuzzleCategory(name: "Pets", items: ["Rex", "Tom", "Kit"]),
    ], clueTexts: ["Ada goes with Hall."])

    private func reopened() throws -> GridPuzzleSession {
        let context = ModelContext(container), id = record.id
        let saved = try #require(try context.fetch(FetchDescriptor<PuzzleRecord>(predicate: #Predicate { $0.id == id })).first)
        return try GridPuzzleSession(record: saved, context: context)
    }

    private func session(of record: PuzzleRecord) throws -> GridPuzzleSession {
        try GridPuzzleSession(record: record, context: container.mainContext)
    }

    @Test func changesStayInThePuzzle() throws {
        let other = try store.createGridPuzzle(from: Self.draft, in: series)
        let before = try series.series(), session = try session(of: record)
        #expect(session.changeItem(ada, to: "Adah", icon: star, values: [age.id: "35"], in: before) == nil)

        #expect(try series.series() == before, "the series is as it was")
        let saved = try reopened(), list = saved.list(ofCategory: 0, in: before)
        #expect(list.items == ["Adah", "Ben", "Cy"])
        #expect(list.icon(for: "Adah") == star && saved.icons(in: before)[ada] == star)
        #expect(list.value(of: age.id, for: "Adah") == "35")
        #expect(list.value(of: eyes.id, for: "Adah") == "Green", "what wasn't changed is still the series'")
        #expect(saved.properties(of: ada, in: before) == .shown)

        let untouched = try self.session(of: other)
        #expect(untouched.itemEdits.isEmpty && untouched.definition.name(of: ada) == "Ada")
        #expect(untouched.list(ofCategory: 0, in: before).value(of: age.id, for: "Ada") == "34")
    }

    @Test func whatWasNotChangedFollowsTheSeries() throws {
        let session = try session(of: record)
        #expect(session.changeItem(ada, to: "Ada", icon: try series.series().lists[0].icon(for: "Ada"), values: [age.id: "35", eyes.id: "Green"],
                                   in: try series.series()) == nil)
        #expect(session.itemEdits.items[ada]?.values.count == 1, "only what differs is kept")
        var edited = try series.series()
        try edited.editList(edited.lists[0].id) {
            try $0.setValue("50", of: age.id, for: "Ada")
            try $0.setValue("Blue", of: eyes.id, for: "Ada")
        }
        let list = session.list(ofCategory: 0, in: edited)
        #expect(list.value(of: age.id, for: "Ada") == "35" && list.value(of: eyes.id, for: "Ada") == "Blue")
    }

    @Test func aValueCanBeClearedInThePuzzle() throws {
        let session = try session(of: record), series = try series.series()
        #expect(session.changeItem(ada, to: "Ada", icon: series.lists[0].icon(for: "Ada"), values: [age.id: " "], in: series) == nil)
        #expect(session.list(ofCategory: 0, in: series).value(of: age.id, for: "Ada") == nil)
    }

    @Test func aCategoryWithAnotherNameKeepsItsValues() throws {
        let session = try session(of: record), series = try series.series()
        var names = PuzzleDraft(title: session.title, definition: session.definition)
        names.categories[0].name = "Suspects"
        #expect(session.setNames(from: names))
        #expect(session.list(ofCategory: 0, in: series).name == "Suspects")
        #expect(session.list(ofCategory: 0, in: series).value(of: age.id, for: "Ada") == "34")
        #expect(session.properties(of: ada, in: series) == .shown)
    }

    @Test func aNameThePuzzleHasIsRefusedAndNothingChanges() throws {
        let session = try session(of: record), series = try series.series()
        #expect(session.changeItem(ada, to: "ben", icon: star, values: [age.id: "35"], in: series) != nil)
        #expect(session.changeItem(ada, to: " ", icon: star, values: [:], in: series) != nil)
        #expect(session.itemEdits.isEmpty && session.definition.name(of: ada) == "Ada")
    }

    @Test func aPuzzleInNoSeriesCanHaveItsOwnIcon() throws {
        let loose = try store.createGridPuzzle(from: Self.draft)
        let session = try session(of: loose)
        #expect(session.changeItem(ada, to: "Ada", icon: star, values: [:], in: nil) == nil)
        #expect(session.icons(in: nil) == [ada: star])
    }

    @Test func puttingThePuzzleInItsOwnSeriesAgainAddsNothing() throws {
        let session = try session(of: record), before = try series.series()
        #expect(session.changeItem(ada, to: "Zed", icon: star, values: [:], in: before) == nil)
        try store.add(record, to: series)
        #expect(try series.series() == before)
    }
}
