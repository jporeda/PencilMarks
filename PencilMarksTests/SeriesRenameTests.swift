// Tests how a series takes in a puzzle's names after they were edited:
// a corrected name is corrected in the series, and nothing another
// puzzle uses is renamed or removed.

import Foundation
import Testing
@testable import PencilMarks

struct SeriesRenameTests {
    private let people = PuzzleCategory(name: "People", items: ["Ada", "Ben", "Cy"])
    private let places = PuzzleCategory(name: "Places", items: ["Attic", "Barn", "Cellar"])

    /// A series holding these categories' names and one name more.
    private func series() -> PuzzleSeries {
        var series = PuzzleSeries(name: "Manor")
        series.merge([people, places, PuzzleCategory(name: "People", items: ["Dot"])])
        return series
    }

    private func renamed(_ change: (inout [PuzzleCategory]) -> Void,
                         others: [[PuzzleCategory]] = []) -> PuzzleSeries {
        var series = series()
        var new = [people, places]
        change(&new)
        series.takeRenames(from: [people, places], to: new, otherPuzzles: others)
        return series
    }

    @Test func aCorrectedItemIsRenamedWhereItWas() {
        let series = renamed { $0[0].items[1] = " Benn " }
        #expect(series.lists[0].items == ["Ada", "Benn", "Cy", "Dot"])
        #expect(series.lists[1].items == ["Attic", "Barn", "Cellar"])
    }

    @Test func aCorrectedCategoryRenamesItsList() {
        let series = renamed { $0[0].name = "Suspects" }
        #expect(series.lists.map(\.name) == ["Suspects", "Places"])
        #expect(series.lists[0].items == ["Ada", "Ben", "Cy", "Dot"])
    }

    @Test func aCategoryAndAnItemCanBeCorrectedTogether() {
        let series = renamed {
            $0[0].name = "Suspects"
            $0[0].items[0] = "Adah"
        }
        #expect(series.lists.map(\.name) == ["Suspects", "Places"])
        #expect(series.lists[0].items == ["Adah", "Ben", "Cy", "Dot"])
    }

    @Test func aNameAnotherPuzzleUsesIsKeptAndTheNewOneAdded() {
        let other = [PuzzleCategory(name: "people", items: ["ben ", "Dot", "Eve"])]
        let series = renamed({ $0[0].items[1] = "Benn" }, others: [other])
        #expect(series.lists[0].items == ["Ada", "Ben", "Cy", "Dot", "Benn"])
    }

    @Test func theSameNameInAnotherPuzzlesOtherCategoryDoesNotStopARename() {
        let other = [PuzzleCategory(name: "Places", items: ["Ben", "Barn", "Attic"])]
        let series = renamed({ $0[0].items[1] = "Benn" }, others: [other])
        #expect(series.lists[0].items == ["Ada", "Benn", "Cy", "Dot"])
    }

    @Test func aNameChangedToOneTheListHasIsLeftAlone() {
        let series = renamed { $0[0].items[1] = "dot" }
        #expect(series.lists[0].items == ["Ada", "Ben", "Cy", "Dot"])
    }

    @Test func namesThatSwapPlacesChangeNothing() {
        let series = renamed {
            $0[0].items[0] = "Ben"
            $0[0].items[1] = "Ada"
        }
        #expect(series.lists.map(\.items) == [["Ada", "Ben", "Cy", "Dot"], ["Attic", "Barn", "Cellar"]])
    }

    @Test func aNameMovedToAnotherSlotIsNotRenamedAway() {
        let series = renamed {
            $0[0].items[0] = "Zed"
            $0[0].items[1] = "Ada"
        }
        #expect(series.lists[0].items == ["Ada", "Ben", "Cy", "Dot", "Zed"])
    }

    /// The person renamed a category to a name the series already has a
    /// list for. Nothing in the series was misspelt, so it stays as it is.
    @Test func aCategoryRenamedToAnotherListsNameChangesNothing() {
        let series = renamed { $0[0].name = "places" }
        #expect(series.lists.map(\.name) == ["People", "Places"])
        #expect(series.lists.map(\.items) == [["Ada", "Ben", "Cy", "Dot"], ["Attic", "Barn", "Cellar"]])
    }

    @Test func onlyTheCapitalsOfANameCanBeCorrected() {
        let series = renamed {
            $0[0].name = "PEOPLE"
            $0[0].items[0] = "ADA"
        }
        #expect(series.lists.map(\.name) == ["PEOPLE", "Places"])
        #expect(series.lists[0].items == ["ADA", "Ben", "Cy", "Dot"])
    }

    @Test func namesThatDidNotChangeKeepTheSeriesSpelling() {
        var series = PuzzleSeries(name: "Manor", lists: [SeriesList(name: "PEOPLE", items: ["ADA", "Ben", "Cy"])])
        var new = [people]
        new[0].items[2] = "Cyd"
        series.takeRenames(from: [people], to: new, otherPuzzles: [])
        #expect(series.lists.map(\.name) == ["PEOPLE"])
        #expect(series.lists[0].items == ["ADA", "Ben", "Cyd"])
    }

    /// The old name is not in the list (it was removed there), so the
    /// new one is added; the names left alone are not put back.
    @Test func aChangedNameTheSeriesNeverHadIsAddedAlone() {
        var series = PuzzleSeries(name: "Manor", lists: [SeriesList(name: "People", items: ["Ada"])])
        var new = [people]
        new[0].items[1] = "Benn"
        series.takeRenames(from: [people], to: new, otherPuzzles: [])
        #expect(series.lists[0].items == ["Ada", "Benn"])
    }

    // MARK: Only what changed reaches the series

    /// The list "People" was renamed "Guests and Household" in the series.
    /// Correcting a place in a puzzle that still says "People" must not
    /// bring a second "People" list back.
    @Test func aListRenamedInTheSeriesIsNotMadeAgain() {
        var series = PuzzleSeries(name: "Manor", lists: [
            SeriesList(name: "Guests and Household", items: ["Ada", "Ben", "Cy"]),
            SeriesList(name: "Places", items: ["Attic", "Barn", "Cellar"])
        ])
        var new = [people, places]
        new[1].items[0] = "Attics"
        series.takeRenames(from: [people, places], to: new, otherPuzzles: [])
        #expect(series.lists.map(\.name) == ["Guests and Household", "Places"])
        #expect(series.lists[0].items == ["Ada", "Ben", "Cy"])
        #expect(series.lists[1].items == ["Attics", "Barn", "Cellar"])
    }

    /// Names removed from the series on purpose stay removed when another
    /// name of the same puzzle is corrected.
    @Test func namesRemovedFromTheSeriesAreNotPutBack() {
        var series = PuzzleSeries(name: "Manor", lists: [SeriesList(name: "People", items: ["Ada"]),
                                                         SeriesList(name: "Places", items: ["Attic"])])
        var new = [people, places]
        new[0].items[0] = "Adah"
        series.takeRenames(from: [people, places], to: new, otherPuzzles: [])
        #expect(series.lists.map(\.items) == [["Adah"], ["Attic"]])
    }

    @Test func anEditThatChangesNoNameChangesNothing() {
        var series = PuzzleSeries(name: "Manor", lists: [SeriesList(name: "Rooms", items: ["Hall"])])
        let before = series
        series.takeRenames(from: [people, places], to: [people, places], otherPuzzles: [])
        #expect(series == before)
    }

    @Test func aChangedItemWhoseCategoryHasNoListDoesNothing() {
        var series = PuzzleSeries(name: "Manor", lists: [SeriesList(name: "Guests", items: ["Ada", "Ben", "Cy"])])
        let before = series
        var new = [people]
        new[0].items[0] = "Adah"
        series.takeRenames(from: [people], to: new, otherPuzzles: [])
        #expect(series == before)
    }

    @Test func aRenamedCategoryThatHadNoListDoesNothing() {
        var series = PuzzleSeries(name: "Manor", lists: [SeriesList(name: "Guests", items: ["Ada", "Ben", "Cy"])])
        let before = series
        var new = [people]
        new[0].name = "Persons"
        series.takeRenames(from: [people], to: new, otherPuzzles: [])
        #expect(series == before)
    }

    /// Another puzzle still calls its category "People", so that list must
    /// stay for it; the renamed category gets a list of its own.
    @Test func aListAnotherPuzzleUsesIsKeptAndTheNewOneAdded() {
        let other = [PuzzleCategory(name: " people", items: ["Dot", "Eve", "Flo"])]
        let series = renamed({ $0[0].name = "Suspects" }, others: [other])
        #expect(series.lists.map(\.name) == ["People", "Places", "Suspects"])
        #expect(series.lists[0].items == ["Ada", "Ben", "Cy", "Dot"])
        #expect(series.lists[2].items == ["Ada", "Ben", "Cy"])
    }

    @Test func aDifferentShapeChangesNothing() {
        var series = series()
        series.takeRenames(from: [people], to: [PuzzleCategory(name: "People", items: ["Zed", "Ben", "Cy"]), places],
                           otherPuzzles: [])
        #expect(series.lists.map(\.items) == [["Ada", "Ben", "Cy", "Dot"], ["Attic", "Barn", "Cellar"]])
    }

    @Test func aFullSeriesSaysSo() {
        var series = PuzzleSeries(name: "S", lists: [SeriesList(name: "A", items: ["x"])])
        #expect(!series.hasFullList && !series.hasEveryList)
        series = PuzzleSeries(name: "S", lists: [SeriesList(name: "A", items: (1...PuzzleSeries.maxItemsPerList).map { "n\($0)" })])
        #expect(series.hasFullList)
        series = PuzzleSeries(name: "S", lists: (1...PuzzleSeries.maxLists).map { SeriesList(name: "L\($0)") })
        #expect(series.hasEveryList)
    }
}
