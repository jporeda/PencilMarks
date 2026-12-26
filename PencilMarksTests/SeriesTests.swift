// Tests a series' own rules: taking in a puzzle's names, and editing with
// no empty or duplicate names.

import Foundation
import Testing
@testable import PencilMarks

struct SeriesTests {
    private func manor() -> PuzzleSeries {
        PuzzleSeries(name: "Manor Mysteries", lists: [
            SeriesList(name: "People", items: ["Ada", "Ben", "Cy"]),
            SeriesList(name: "Places", items: ["Library", "Garden"])
        ])
    }

    @Test func mergeAddsOnlyNewNamesAtTheEnd() {
        var series = manor()
        let ids = series.lists.map(\.id)
        series.merge([
            PuzzleCategory(name: " people ", items: ["BEN", " Dot ", "ada", "Eve"]),
            PuzzleCategory(name: "Things", items: ["Key", "Rope"])
        ])
        #expect(series.lists.map(\.name) == ["People", "Places", "Things"])
        #expect(series.lists[0].items == ["Ada", "Ben", "Cy", "Dot", "Eve"])
        #expect(series.lists[1].items == ["Library", "Garden"])
        #expect(series.lists[2].items == ["Key", "Rope"])
        #expect(Array(series.lists.map(\.id).prefix(2)) == ids)
    }

    @Test func mergeSkipsEmptyNamesAndRepeatsInOnePuzzle() {
        var series = PuzzleSeries(name: "S")
        series.merge([
            PuzzleCategory(name: "  ", items: ["Lost"]),
            PuzzleCategory(name: "People", items: ["Ada", " ", "", "ADA"]),
            PuzzleCategory(name: "PEOPLE", items: ["Ben"])
        ])
        #expect(series.lists.map(\.name) == ["People"])
        #expect(series.lists[0].items == ["Ada", "Ben"])
    }

    @Test func mergingTheSameNamesTwiceChangesNothing() {
        var series = manor()
        let categories = [PuzzleCategory(name: "Things", items: ["Key"])]
        series.merge(categories)
        let once = series
        series.merge(categories)
        #expect(series == once)
    }

    @Test func mergeStopsAtTheCaps() {
        var series = PuzzleSeries(name: "S")
        series.merge((1...PuzzleSeries.maxLists + 3).map { PuzzleCategory(name: "List \($0)", items: ["a"]) })
        #expect(series.lists.count == PuzzleSeries.maxLists)
        series.merge([PuzzleCategory(name: "List 1",
                                     items: (1...PuzzleSeries.maxItemsPerList + 5).map { "n\($0)" })])
        #expect(series.lists[0].items.count == PuzzleSeries.maxItemsPerList)
        #expect(series.lists[0].items.first == "a")
        #expect(series.problem == nil)
    }

    @Test func editsAreTrimmedAndApplied() throws {
        var series = manor()
        let people = series.lists[0].id
        let places = series.lists[1].id
        try series.rename(to: "  Hall Mysteries ")
        try series.renameList(people, to: " Guests ")
        try series.renameItem(at: 1, in: people, to: " Bea ")
        try series.removeItem(at: 0, in: people)
        try series.addItem(" Dot ", to: people)
        let things = try series.addList(named: " Things ")
        try series.removeList(places)
        #expect(series.name == "Hall Mysteries")
        #expect(series.lists.map(\.name) == ["Guests", "Things"])
        #expect(series.lists[0].items == ["Bea", "Cy", "Dot"])
        #expect(series.lists[1].id == things)
        #expect(series.problem == nil)
    }

    @Test func emptyAndDuplicateNamesAreRefused() throws {
        var series = manor()
        let before = series
        let people = series.lists[0].id
        #expect(throws: SeriesProblem.missingSeriesName) { try series.rename(to: " \n") }
        #expect(throws: SeriesProblem.missingListName) { try series.renameList(people, to: " ") }
        #expect(throws: SeriesProblem.duplicateListName) { try series.renameList(people, to: " PLACES") }
        #expect(throws: SeriesProblem.duplicateListName) { try series.addList(named: "people") }
        #expect(throws: SeriesProblem.missingItemName) { try series.renameItem(at: 0, in: people, to: "") }
        #expect(throws: SeriesProblem.duplicateItemName) { try series.renameItem(at: 0, in: people, to: "ben ") }
        #expect(throws: SeriesProblem.duplicateItemName) { try series.addItem("CY", to: people) }
        #expect(throws: SeriesProblem.notFound) { try series.renameItem(at: 3, in: people, to: "X") }
        #expect(throws: SeriesProblem.notFound) { try series.removeItem(at: -1, in: people) }
        #expect(throws: SeriesProblem.notFound) { try series.removeList(UUID()) }
        #expect(series == before)
    }

    @Test func aNameMayChangeOnlyItsCapitals() throws {
        var series = manor()
        let people = series.lists[0].id
        try series.renameList(people, to: "PEOPLE")
        try series.renameItem(at: 0, in: people, to: "ADA")
        #expect(series.lists[0].name == "PEOPLE")
        #expect(series.lists[0].items[0] == "ADA")
    }

    @Test func addingStopsAtTheCaps() throws {
        var series = PuzzleSeries(name: "S")
        for number in 1...PuzzleSeries.maxLists { try series.addList(named: "List \(number)") }
        #expect(throws: SeriesProblem.tooManyLists) { try series.addList(named: "One more") }
        let first = series.lists[0].id
        for number in 1...PuzzleSeries.maxItemsPerList { try series.addItem("n\(number)", to: first) }
        #expect(throws: SeriesProblem.tooManyItems) { try series.addItem("One more", to: first) }
    }

    @Test(arguments: [
        (PuzzleSeries(name: " "), SeriesProblem.missingSeriesName),
        (PuzzleSeries(name: "S", lists: [SeriesList(name: "")]), .missingListName),
        (PuzzleSeries(name: "S", lists: [SeriesList(name: "A"), SeriesList(name: " a")]), .duplicateListName),
        (PuzzleSeries(name: "S", lists: [SeriesList(name: "A", items: ["x", " "])]), .missingItemName),
        (PuzzleSeries(name: "S", lists: [SeriesList(name: "A", items: ["x", "X "])]), .duplicateItemName),
        (PuzzleSeries(name: "S", lists: (0...PuzzleSeries.maxLists).map { SeriesList(name: "L\($0)") }),
         .tooManyLists),
        (PuzzleSeries(name: "S", lists: [SeriesList(name: "A", items: (0...PuzzleSeries.maxItemsPerList).map { "n\($0)" })]),
         .tooManyItems)
    ])
    func aWholeSeriesIsChecked(series: PuzzleSeries, expected: SeriesProblem) {
        #expect(series.problem == expected)
    }
}
