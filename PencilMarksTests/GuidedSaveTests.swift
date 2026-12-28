// Tests saving a puzzle from the guided photo import: the series and the
// puzzle in one save or nothing, and the series taken as it is then.

import Foundation
import SwiftData
import Testing
@testable import PencilMarks

@MainActor
struct GuidedSaveTests {
    private let container: ModelContainer
    private var store: PuzzleStore { PuzzleStore(context: container.mainContext) }

    init() throws {
        container = try PuzzleStore.makeContainer(inMemory: true)
    }

    @Test func theSeriesAndThePuzzleAreSavedTogether() throws {
        let series = try store.createSeries(named: "Manor", lists: [SeriesList(name: "People", items: ["Ada", "Zoe"])])
        let folder = try store.makeFolder(named: "One", in: series.id)
        var work = Guided.ready()
        work.folderID = folder.id
        let puzzle = try store.saveGuidedPuzzle(work, inSeriesWithID: series.id)
        #expect(!container.mainContext.hasChanges)
        #expect(puzzle.title == "Supper")
        #expect(puzzle.seriesID == series.id && puzzle.folderID == folder.id)
        let definition = try JSONDecoder().decode(GridDefinition.self, from: puzzle.definitionData)
        #expect(definition.categories.map(\.name) == ["People", "Places", "Things"])
        #expect(definition.categories[0].items == Guided.people)
        #expect(try JSONDecoder().decode([Clue].self, from: puzzle.cluesData).count == 2)
        let lists = try series.series().lists
        #expect(lists.map(\.name) == ["People", "Places", "Things"])
        #expect(lists[0].items == ["Ada", "Zoe", "Ben", "Cy", "Dot"])
        #expect(series.isSetUp == true)
    }

    @Test func anUntickedItemIsInTheSeriesAndNotInThePuzzle() throws {
        let series = try store.createSeries(named: "Manor")
        var work = Guided.ready()
        let id = Guided.check(Guided.read("Cakes", ["Lemon", "Plum", "Cherry", "Ginger", "Walnut"]), in: &work)
        let cakes = try #require(work.category(id))
        work.edit(id) { $0.setTicked(false, Guided.id(of: "Walnut", in: cakes)) }
        #expect(work.next(id, lists: []) == .added)
        let puzzle = try store.saveGuidedPuzzle(work, inSeriesWithID: series.id)
        let definition = try JSONDecoder().decode(GridDefinition.self, from: puzzle.definitionData)
        #expect(definition.categories[3].items == ["Lemon", "Plum", "Cherry", "Ginger"])
        #expect(try series.series().list(named: "Cakes")?.items == ["Lemon", "Plum", "Cherry", "Ginger", "Walnut"])
    }

    @Test func aLeftOutItemItsValuesAndDrawingAreNowhere() throws {
        let series = try store.createSeries(named: "Manor")
        var work = Guided.ready()
        let drawing = Data([1, 2, 3])
        let id = Guided.check(Guided.read("Cakes", ["Lemon", "Plum", "Cherry", "Ginger", "Walnut"],
                                          hair: ["Tart", "Sweet", "Red", "Hot", "Secret"], drawing: drawing), in: &work)
        let cakes = try #require(work.category(id))
        work.edit(id) { $0.leaveOut(Guided.id(of: "Walnut", in: cakes)) }
        _ = work.next(id, lists: [])
        let puzzle = try store.saveGuidedPuzzle(work, inSeriesWithID: series.id)

        let list = try #require(try series.series().list(named: "Cakes"))
        #expect(list.items == ["Lemon", "Plum", "Cherry", "Ginger"])
        #expect(list.icon(for: "Lemon").picture == drawing, "the others keep their drawings")
        let saved = String(decoding: series.listsData, as: UTF8.self) + String(decoding: puzzle.definitionData, as: UTF8.self)
        #expect(!saved.contains("Walnut") && !saved.contains("Secret"))
        #expect(saved.contains("Tart"))
    }

    @Test func theSeriesIsTakenAsItIsWhenSaving() throws {
        let series = try store.createSeries(named: "Manor", lists: [SeriesList(name: "People", items: ["Ada"])])
        let work = Guided.ready()
        // Meanwhile, as another device might: an item, a category and a new name for the series.
        var changed = try series.series()
        try changed.editList(changed.lists[0].id) { try $0.addItem("Eve") }
        try changed.addList(named: "Pets")
        try changed.rename(to: "Old Manor")
        try store.updateSeries(series, to: changed)

        try store.saveGuidedPuzzle(work, inSeriesWithID: series.id)
        let after = try series.series()
        #expect(after.name == "Old Manor", "found by its id, not its name")
        #expect(after.lists.map(\.name) == ["People", "Pets", "Places", "Things"])
        #expect(after.lists[0].items == ["Ada", "Eve", "Ben", "Cy", "Dot"])
    }

    @Test func aDifferenceTheSeriesGainedStopsTheSaveUntilItIsChosen() throws {
        let series = try store.createSeries(named: "Manor")
        var work = Guided.ready()
        var changed = try series.series()
        try changed.addList(SeriesList(name: "People", items: ["Adda"]))
        try store.updateSeries(series, to: changed)
        let before = series.listsData

        #expect(throws: GuidedSaveProblem.differences([work.inPuzzle[0].id])) {
            try store.saveGuidedPuzzle(work, inSeriesWithID: series.id)
        }
        #expect(series.listsData == before)
        #expect(try store.puzzles(in: series).isEmpty)
        #expect(!container.mainContext.hasChanges)

        let people = work.inPuzzle[0]
        guard case .name(let name, _) = people.differences(from: try series.series().lists[0])[0].kind else { return }
        work.edit(people.id) { $0.choose(.addBoth, for: name) }
        try store.saveGuidedPuzzle(work, inSeriesWithID: series.id)
        #expect(try series.series().lists[0].items == ["Adda", "Ada", "Ben", "Cy", "Dot"])
    }

    @Test func aPuzzleThatIsNotReadyChangesNothing() throws {
        let series = try store.createSeries(named: "Manor")
        var work = Guided.ready()
        work.typeName("")
        #expect(throws: GuidedSaveProblem.notReady("Type a name for the puzzle to save it.")) {
            try store.saveGuidedPuzzle(work, inSeriesWithID: series.id)
        }
        #expect(try series.series().lists.isEmpty)
        #expect(throws: PuzzleStoreError.self) { try store.saveGuidedPuzzle(Guided.ready(), inSeriesWithID: UUID()) }
    }

    /// Two names on the page that are both kept as one item of the series would make a puzzle
    /// with that item twice, so the person is asked again and nothing is saved.
    @Test func aPuzzleThatCantBeMadeLeavesItsSeriesAndWhatElseWaitsInTheContext() throws {
        let series = try store.createSeries(named: "Manor", lists: [SeriesList(name: "People", items: ["Benn"])])
        let other = try store.createSeries(named: "Other")
        var work = GuidedImport()
        for (name, items) in [("People", ["Ben", "Bennn", "Cy", "Dot"]), ("Places", Guided.places), ("Things", Guided.things)] {
            _ = work.next(Guided.check(Guided.read(name, items), in: &work), lists: [])
        }
        work.typeName("Supper")
        work.skipClues()
        let people = work.inPuzzle[0]
        for difference in people.differences(from: try series.series().lists[0]) {
            guard case .name(let name, _) = difference.kind else { continue }
            work.edit(people.id) { $0.choose(.keep, for: name) }
        }
        #expect(!work.blocks(lists: try series.series().lists).isEmpty)
        let before = (lists: series.listsData, updated: series.updatedAt, isSetUp: series.isSetUp)
        other.title = "Renamed, not saved yet"

        #expect(throws: GuidedSaveProblem.differences([people.id])) { try store.saveGuidedPuzzle(work, inSeriesWithID: series.id) }
        #expect(series.listsData == before.lists && series.updatedAt == before.updated && series.isSetUp == before.isSetUp)
        #expect(try store.puzzles(in: series).isEmpty)
        #expect(other.title == "Renamed, not saved yet", "only this series is put back")
    }

    @Test func aFailedSaveLeavesTheSeriesAndItsPuzzlesAsTheyWere() throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("guided-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        let url = folder.appendingPathComponent("a.store")
        var id = UUID()
        do {
            let container = try ModelContainer(for: PuzzleStore.schema, configurations: ModelConfiguration(schema: PuzzleStore.schema, url: url))
            let store = PuzzleStore(context: container.mainContext)
            let series = try store.createSeries(named: "Manor", lists: [SeriesList(name: "People", items: ["Ada"])])
            try store.createGridPuzzle(from: OrganizedLibrary.draft("Manor 1"), in: series)
            id = series.id
        }
        let config = ModelConfiguration(schema: PuzzleStore.schema, url: url, allowsSave: false)
        let container = try ModelContainer(for: PuzzleStore.schema, configurations: config)
        let store = PuzzleStore(context: container.mainContext)
        let before = try store.libraryContents()
        let series = try #require(try store.series(withID: id))
        let lists = series.listsData

        #expect(throws: (any Error).self) { try store.saveGuidedPuzzle(Guided.ready(), inSeriesWithID: id) }
        #expect(!container.mainContext.hasChanges)
        #expect(try store.libraryContents() == before)
        #expect(series.listsData == lists)
        #expect(try store.puzzles(in: series).count == 1)
    }

    @Test func theLastPuzzleIsTheNewestByTheDateItWasMade() throws {
        let series = try store.createSeries(named: "Manor")
        #expect(try store.lastPuzzleChoices(inSeriesWithID: series.id) == nil)
        let old = try store.createGridPuzzle(from: OrganizedLibrary.draft("Old"), in: series)
        old.createdAt = Date(timeIntervalSince1970: 1_000)
        var work = Guided.ready()
        work.typeName("Newest")
        let newest = try store.saveGuidedPuzzle(work, inSeriesWithID: series.id)
        newest.createdAt = Date(timeIntervalSince1970: 2_000)
        let last = try #require(try store.lastPuzzleChoices(inSeriesWithID: series.id))
        #expect(last.title == "Newest")
        #expect(last.choices.map(\.list.name) == ["People", "Places", "Things"])

        newest.definitionData = Data("not a puzzle".utf8)
        #expect(try store.lastPuzzleChoices(inSeriesWithID: series.id) == nil, "nothing is offered from one that can't be read")
    }
}
