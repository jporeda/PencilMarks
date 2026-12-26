// Tests the parts of the series screens that came out of the first tester
// round: the series a new puzzle starts in, choosing many names at once,
// adding several names in a row, and where deleting a series leads.

import Foundation
import Testing
@testable import PencilMarks

/// A new puzzle starts in the series the last one was saved in.
struct LastSeriesTests {
    /// Defaults of its own, so the app's are never touched.
    private func defaults() throws -> UserDefaults {
        let name = "LastSeriesTests-\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: name))
        defaults.removePersistentDomain(forName: name)
        return defaults
    }

    private let manor = PuzzleSeries(name: "Manor")
    private let farm = PuzzleSeries(name: "Farm")

    @Test func nothingIsRememberedBeforeTheFirstSave() throws {
        #expect(LastSeries(defaults: try defaults()).id == nil)
    }

    @Test func theSeriesOfTheLastSaveIsRememberedAndNoneReplacesIt() throws {
        let defaults = try defaults()
        LastSeries(defaults: defaults).remember(manor.id)
        #expect(LastSeries(defaults: defaults).id == manor.id)
        LastSeries(defaults: defaults).remember(farm.id)
        #expect(LastSeries(defaults: defaults).id == farm.id)
        LastSeries(defaults: defaults).remember(nil)
        #expect(LastSeries(defaults: defaults).id == nil)
    }

    @Test func aNewPuzzleStartsInTheRememberedSeries() {
        var series = SetupSeries(all: [farm, manor])
        series.start(with: manor.id)
        #expect(series.choice == .existing(manor.id))
        #expect(series.selected == manor)
    }

    @Test func aRememberedSeriesThatWasDeletedMeansNone() {
        var series = SetupSeries(all: [farm])
        series.start(with: manor.id)
        #expect(series.choice == .none)
    }

    @Test func nothingRememberedMeansNone() {
        var series = SetupSeries(all: [farm, manor])
        series.start(with: nil)
        #expect(series.choice == .none)
    }

    @Test func aChoiceThePersonMadeIsNotReplaced() {
        var series = SetupSeries(all: [farm, manor])
        series.choice = .new
        series.start(with: manor.id)
        #expect(series.choice == .new)
        series.choice = .existing(farm.id)
        series.start(with: manor.id)
        #expect(series.choice == .existing(farm.id))
    }
}

/// "Choose All" and "Choose None" in the names picker.
struct SeriesPickerChooseAllTests {
    private let people = SeriesList(name: "People", items: ["Ada", "Ben", "Cy", "Dot", "Eve", "Flo"])
    private let pets = SeriesList(name: "Pets", items: ["Rex", "Tom", "Uma"])

    /// A picker for the first category of a form of four items, with these names typed.
    private func picker(_ list: SeriesList, typed: [String] = []) -> SeriesPicker {
        var form = SetupForm(draft: .blank())
        for (index, item) in typed.enumerated() {
            form.setItemName(item, category: 0, item: index)
        }
        return SeriesPicker(list: list, of: [people, pets], category: 0, in: form.draft)
    }

    @Test func aListThatFitsIsChosenWhole() {
        var picker = picker(pets)
        #expect(picker.limit == 4)
        #expect(picker.chooseAllLabel == "Choose All")
        #expect(picker.canChooseAll)
        picker.chooseAll()
        #expect(picker.chosenItems == ["Rex", "Tom", "Uma"])
        #expect(!picker.canChooseAll, "nothing more to choose")
    }

    @Test func aLongerListSaysHowManyAndTakesTheFirstOnes() {
        var picker = picker(people)
        #expect(picker.chooseAllLabel == "Choose First 4")
        picker.toggle("Flo")
        picker.chooseAll()
        #expect(picker.chosenItems == ["Ada", "Ben", "Cy", "Dot"], "the first four, not Flo and three more")
        #expect(picker.chosenCount == 4)
        #expect(!picker.canChooseAll)
    }

    @Test func typedNamesKeepTheirPlacesWhenChoosingAll() {
        var picker = picker(people, typed: ["Zed", "Yan"])
        #expect(picker.extras == ["Zed", "Yan"])
        #expect(picker.chooseAllLabel == "Choose First 2")
        picker.chooseAll()
        #expect(picker.chosenItems == ["Ada", "Ben"])
        #expect(picker.keptExtras == ["Zed", "Yan"])
        #expect(picker.chosenCount == picker.limit)
    }

    @Test func oneFreePlaceIsWordedAsOneName() {
        let picker = picker(people, typed: ["Zed", "Yan", "Xi"])
        #expect(picker.chooseAllLabel == "Choose the First Name")
    }

    @Test func withNoRoomOrNoNamesThereIsNothingToChoose() {
        var full = picker(people, typed: ["Zed", "Yan", "Xi", "Wu"])
        #expect(!full.canChooseAll)
        full.chooseAll()
        #expect(full.chosenItems.isEmpty && full.keptExtras.count == 4)
        #expect(!picker(SeriesList(name: "Empty")).canChooseAll)
    }

    @Test func chooseNoneUnticksTheListAndKeepsTypedNames() {
        var picker = picker(people, typed: ["Zed"])
        #expect(!picker.canClearList)
        picker.chooseAll()
        #expect(picker.canClearList)
        picker.clearList()
        #expect(picker.chosenItems.isEmpty)
        #expect(picker.keptExtras == ["Zed"], "a typed name is never lost by Choose None")
        #expect(!picker.canClearList)
    }

    @Test func theLinesUnderTheNamesDoNotSaySlots() {
        for line in [SetupWording.pickerFooter(isFull: false), SetupWording.pickerFooter(isFull: true)] {
            #expect(!line.lowercased().contains("slot"))
        }
        #expect(SetupWording.pickerFooter(isFull: false) != SetupWording.pickerFooter(isFull: true))
    }
}

/// Typing one name, or several in a row, in a name sheet.
struct SeriesNameEntryTests {
    /// Saves names into a list the way the series does, refusing empty and repeated ones.
    private final class Saved {
        var names: [String] = []
        func save(_ text: String) -> String? {
            if text.trimmed.isEmpty { return "empty" }
            if names.contains(where: { $0.nameKey == text.nameKey }) { return "duplicate" }
            names.append(text.trimmed)
            return nil
        }
    }

    @Test func returnAddsANameAndClearsTheFieldForTheNext() {
        let saved = Saved()
        var entry = SeriesNameEntry(text: "", keepsOpen: true)
        for name in ["Ada", " Ben ", "Cy"] {
            entry.text = name
            do { let closed = entry.submit(saved.save); #expect(!closed, "the sheet stays open") }
            #expect(entry.text.isEmpty)
        }
        #expect(saved.names == ["Ada", "Ben", "Cy"])
        #expect(entry.addedText == "Added: Ada, Ben, Cy")
        #expect(entry.problem == nil)
    }

    /// One Return press reported twice, in either order the field may do it.
    @Test func aReturnReportedTwiceAddsOnceAndShowsNoProblem() {
        let saved = Saved()
        var entry = SeriesNameEntry(text: "Ada", keepsOpen: true)
        entry.submit(saved.save)
        entry.submit(saved.save)
        #expect(saved.names == ["Ada"])
        #expect(entry.problem == nil, "an empty field after an add is not a mistake")

        entry.text = "Ben"
        entry.submit(saved.save)
        entry.text = "Ben"
        entry.submit(saved.save)
        #expect(saved.names == ["Ada", "Ben"])
        #expect(entry.problem == nil, "no false duplicate")
        #expect(entry.text.isEmpty)
    }

    @Test func aRefusedNameStaysInTheFieldWithItsProblem() {
        let saved = Saved()
        saved.names = ["Ada"]
        var entry = SeriesNameEntry(text: "ada", keepsOpen: true)
        do { let closed = entry.submit(saved.save); #expect(!closed) }
        #expect(entry.text == "ada")
        #expect(entry.problem == "duplicate")
        do { let closed = entry.confirm(saved.save); #expect(!closed, "Done does not close over a refused name") }
        entry.text = "Adah"
        do { let closed = entry.confirm(saved.save); #expect(closed) }
        #expect(saved.names == ["Ada", "Adah"])
    }

    @Test func doneSavesWhatIsStillTypedAndClosesWhenNothingIs() {
        let saved = Saved()
        var entry = SeriesNameEntry(text: "", keepsOpen: true)
        do { let closed = entry.confirm(saved.save); #expect(closed, "nothing typed: just close") }
        #expect(saved.names.isEmpty && entry.problem == nil)
        entry.text = "Ada"
        do { let closed = entry.confirm(saved.save); #expect(closed) }
        #expect(saved.names == ["Ada"])
    }

    @Test func aSheetForOneNameClosesOnceAndSavesOnce() {
        let saved = Saved()
        var entry = SeriesNameEntry(text: "Manor", keepsOpen: false)
        do { let closed = entry.submit(saved.save); #expect(closed) }
        do { let closed = entry.submit(saved.save); #expect(!closed, "the second report of Return does nothing") }
        do { let closed = entry.confirm(saved.save); #expect(!closed) }
        #expect(saved.names == ["Manor"])
        #expect(entry.problem == nil)
        #expect(entry.addedText == nil)
    }

    @Test func aSheetForOneNameStaysOpenOnAnEmptyName() {
        let saved = Saved()
        var entry = SeriesNameEntry(text: " ", keepsOpen: false)
        do { let closed = entry.confirm(saved.save); #expect(!closed) }
        #expect(entry.problem == "empty")
    }

    @Test func onlyAddingNamesKeepsItsSheetOpen() {
        let list = UUID()
        let edits: [SeriesNameEdit] = [.renameSeries, .addList, .renameList(list), .renameItem(list: list, index: 0)]
        #expect(edits.allSatisfy { !$0.addsSeveral })
        #expect(SeriesNameEdit.addItem(list: list).addsSeveral)
    }

    /// Renaming a series does change what saved puzzles show (the library
    /// line), so its sheet must not say they keep the names they have.
    @Test func renamingASeriesDoesNotClaimPuzzlesKeepTheirNames() throws {
        let hint = try #require(SeriesNameEdit.renameSeries.hint)
        #expect(!hint.contains("keep the names"))
        #expect(SeriesNameEdit.renameList(UUID()).hint?.contains("keep the names") == true)
    }
}

/// Where the app goes after a series is deleted from its own page.
struct RootRouteTests {
    private let deleted = UUID()

    @Test func withSeriesLeftItGoesBackToTheListOfSeries() {
        let path: [RootRoute] = [.seriesList, .series(deleted)]
        #expect(RootRoute.path(path, afterDeletingSeries: deleted, seriesRemain: true) == [.seriesList])
    }

    @Test func withNoSeriesLeftItGoesBackToTheLibrary() {
        let path: [RootRoute] = [.seriesList, .series(deleted)]
        #expect(RootRoute.path(path, afterDeletingSeries: deleted, seriesRemain: false).isEmpty)
    }

    @Test func whatTheSheetSaysItDid() {
        #expect(PuzzleSeriesWording.added(to: "Manor", moved: false) == "Added to Manor")
        #expect(PuzzleSeriesWording.added(to: "Manor", moved: true) == "Moved to Manor")
        #expect(PuzzleSeriesWording.removed(from: "Manor") == "Removed from Manor")
    }
}
