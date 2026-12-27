// Tests what a series' page says while it is being set up, when it stops
// saying it, and how the names in a category are summed up.

import Foundation
import SwiftData
import Testing
@testable import PencilMarks

struct SeriesSetupGuideTests {
    private func guide(_ lists: [(String, Int)]) -> SeriesSetupGuide {
        SeriesSetupGuide(PuzzleSeries(name: "Manor", lists: lists.map { name, count in
            SeriesList(name: name, items: (0..<count).map { "\(name)\($0)" })
        }))
    }

    @Test func thereIsOneNextStepAtATime() {
        let empty = guide([])
        #expect(empty.suggestions == ["People", "Places", "Things"])
        #expect(empty.nextStep?.title == "Set Up People")
        #expect(empty.progressText == "0 of 3 categories ready")
        #expect(guide([("People", 2)]).nextStep?.title == "Add Items to People")
        let one = guide([("People", 5)])
        #expect(one.readyCount == 1 && one.suggestions == ["Places", "Things"])
        #expect(one.nextStep?.title == "Set Up Places")
        let done = guide([("A", 3), ("B", 3), ("C", 3), ("D", 0)])
        #expect(done.readyCount == 3 && done.nextStep == nil && done.suggestions.isEmpty)
    }

    @Test func aCategoryNamedOtherwiseTakesASuggestionsPlace() {
        #expect(guide([("Guests", 3)]).suggestions == ["Places", "Things"])
        #expect(guide([("People", 3), ("Rooms", 3)]).suggestions == ["Things"])
        #expect(guide([("things", 3)]).suggestions == ["People", "Places"])
    }

    @Test func aShortCategorySaysHowManyItNeeds() {
        #expect(SeriesSetupGuide.countText(of: SeriesList(name: "P", items: ["a", "b"])) == "2 items, 1 more needed")
        #expect(SeriesSetupGuide.countText(of: SeriesList(name: "P", items: ["a", "b", "c"])) == "3 items")
    }

    @MainActor
    @Test func theGuideGoesForGood() throws {
        let container = try PuzzleStore.makeContainer(inMemory: true)
        let store = PuzzleStore(context: container.mainContext)
        let ready = ["A", "B", "C"].map { SeriesList(name: $0, items: ["1", "2", "3"]) }
        let record = try store.createSeries(named: "Manor", lists: Array(ready.prefix(2)))
        #expect(record.isSetUp == nil)
        try store.updateSeries(record, to: PuzzleSeries(id: record.id, name: "Manor", lists: ready))
        try store.updateSeries(record, to: PuzzleSeries(id: record.id, name: "Manor"))
        #expect(record.isSetUp == true, "emptied again, it is still set up")

        let farm = try store.createSeries(named: "Farm")
        let puzzle = try store.createGridPuzzle(from: SamplePuzzle.draft, in: farm)
        try store.delete(puzzle)
        #expect(farm.isSetUp == true)
    }

    // MARK: Names under a category

    @Test func aLongListOfNamesIsCutShortByCount() {
        let names = (1...24).map { "N\($0)" }
        #expect(NameSummary(Array(names.prefix(12)), inLargeText: false).moreText == nil)
        let summary = NameSummary(names, inLargeText: false)
        #expect(summary.names.count == 10 && summary.moreText == "and 14 more")
        let large = NameSummary(Array(names.prefix(12)), inLargeText: true)
        #expect(large.names.count == 5 && large.moreText == "and 7 more")
    }

    @Test func aNameIsNeverBrokenAtItsSpaces() {
        let summary = NameSummary(["Ada", "Alexandra Montgomery"], inLargeText: false)
        #expect(summary.line == "Ada, Alexandra\u{00A0}Montgomery")
        #expect(summary.spoken == "Ada, Alexandra Montgomery")
    }

    @Test func finishedPuzzlesFoldOnlyWhenThereAreMoreThanThree() {
        func sections(_ count: Int) -> PuzzleSections {
            PuzzleSections((0..<count).map { _ in
                PuzzleEntry(id: UUID(), title: "P", summary: "", updatedAt: .distantPast, isFinished: true)
            })
        }
        #expect(!sections(3).foldsFinished)
        #expect(sections(4).foldsFinished)
    }
}
