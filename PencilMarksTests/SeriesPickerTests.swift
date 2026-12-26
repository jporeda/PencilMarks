// Tests the setup form's series parts: what the "Choose from Series" picker
// ticks, caps and hands back, and what the Series row allows.

import Foundation
import SwiftData
import SwiftUI
import Testing
import UIKit
@testable import PencilMarks

struct SeriesPickerTests {
    private let people = SeriesList(name: "People", items: ["Ada", "Ben", "Cy", "Dot", "Eve", "Flo"])
    private let places = SeriesList(name: "Places", items: ["Attic", "Barn"])

    /// A form of three categories of four items, the first with these names.
    private func form(category name: String = "", items: [String] = []) -> SetupForm {
        var form = SetupForm(draft: .blank())
        form.setCategoryName(name, category: 0)
        for (index, item) in items.enumerated() {
            form.setItemName(item, category: 0, item: index)
        }
        return form
    }

    private func picker(_ list: SeriesList, in form: SetupForm) -> SeriesPicker {
        SeriesPicker(list: list, of: [people, places], category: 0, in: form.draft)
    }

    @Test func namesAlreadyInTheCategoryStartTicked() {
        let picker = picker(people, in: form(category: "people", items: [" ben ", "ADA", "", ""]))
        #expect(picker.chosenItems == ["Ada", "Ben"])
        #expect(picker.extras.isEmpty)
        #expect(picker.limit == 4)
        #expect(picker.header == "Choose up to 4 · 2 chosen")
    }

    @Test func tickingStopsAtTheNumberOfSlots() {
        var picker = picker(people, in: form())
        for name in people.items { picker.toggle(name) }
        #expect(picker.chosenItems == ["Ada", "Ben", "Cy", "Dot"])
        #expect(picker.header == "Choose up to 4 · 4 chosen")
        #expect(!picker.canToggle("Eve"))
        #expect(picker.canToggle("Ada"), "a ticked name can always be unticked")
        picker.toggle("Ada")
        #expect(picker.canToggle("Eve"))
        picker.toggle("Eve")
        #expect(picker.chosenItems == ["Ben", "Cy", "Dot", "Eve"])
    }

    @Test func fewerThanTheSlotsLeavesBlanksForTyping() {
        var form = form()
        var picker = picker(people, in: form)
        picker.toggle("Cy")
        picker.toggle("Ada")
        picker.apply(to: &form, category: 0)
        #expect(form.categoryName(0) == "People")
        #expect(form.draft.categories[0].items == ["Ada", "Cy", "", ""])
        form.setItemName("Zed", category: 0, item: 2)
        #expect(form.itemName(category: 0, item: 2) == "Zed", "fields stay editable after filling")
    }

    @Test func typedNamesNotInTheListAreKeptAfterTheChosenOnes() {
        var form = form(category: "Who", items: ["Zed", "Ben", " Yan ", ""])
        var picker = picker(people, in: form)
        #expect(picker.extras == ["Zed", "Yan"])
        #expect(picker.isTicked("Zed") && picker.isTicked("Yan") && picker.isTicked("Ben"))
        #expect(picker.header == "Choose up to 4 · 3 chosen")
        picker.toggle("Ada")
        #expect(!picker.canToggle("Cy"), "extras count towards the slots")
        picker.apply(to: &form, category: 0)
        #expect(form.draft.categories[0].items == ["Ada", "Ben", "Zed", "Yan"])
    }

    @Test func anUntickedExtraIsLeftOutAndFreesItsSlot() {
        var form = form(items: ["Zed", "Yan", "Xi", "Wu"])
        var picker = picker(people, in: form)
        #expect(!picker.canToggle("Ada"))
        picker.toggle("Yan")
        picker.toggle("Ada")
        picker.apply(to: &form, category: 0)
        #expect(form.draft.categories[0].items == ["Ada", "Zed", "Xi", "Wu"])
    }

    @Test func switchingListsDropsTheOtherListsNamesAndKeepsTypedOnes() {
        var form = form(category: "People", items: ["Ada", " ben", "Zed", ""])
        var picker = picker(places, in: form)
        #expect(picker.extras == ["Zed"], "People's names are not carried into Places")
        #expect(picker.chosenCount == 1)
        picker.toggle("Barn")
        picker.apply(to: &form, category: 0)
        #expect(form.categoryName(0) == "Places")
        #expect(form.draft.categories[0].items == ["Barn", "Zed", "", ""])
    }

    @Test func aNameTypedTwiceIsOneExtra() {
        var form = form(items: ["Zed", "zed ", "Ada", ""])
        let picker = picker(people, in: form)
        #expect(picker.extras == ["Zed"])
        #expect(picker.chosenCount == 2)
        picker.apply(to: &form, category: 0)
        #expect(form.draft.categories[0].items == ["Ada", "Zed", "", ""])
    }

    @Test func anEmptyListOnlyKeepsWhatWasTyped() {
        var form = form(items: ["Zed", "", "", ""])
        let picker = picker(SeriesList(name: "Pets"), in: form)
        #expect(picker.chosenItems.isEmpty)
        picker.apply(to: &form, category: 0)
        #expect(form.categoryName(0) == "Pets")
        #expect(form.draft.categories[0].items == ["Zed", "", "", ""])
    }

    @Test func aCategoryThatIsNotThereHasNoSlots() {
        var form = form()
        var picker = SeriesPicker(list: people, of: [people, places], category: 9, in: form.draft)
        #expect(picker.limit == 0)
        picker.toggle("Ada")
        #expect(picker.chosenCount == 0)
        let before = form
        picker.apply(to: &form, category: 9)
        #expect(form == before)
    }

    @Test func otherCategoriesAreNotTouched() {
        var form = form()
        form.setCategoryName("Places", category: 1)
        form.setItemName("Attic", category: 1, item: 0)
        var picker = picker(people, in: form)
        picker.toggle("Ada")
        picker.apply(to: &form, category: 0)
        #expect(form.draft.categories[1].name == "Places")
        #expect(form.draft.categories[1].items == ["Attic", "", "", ""])
    }

    // MARK: The Series row

    private func row() -> SetupSeries {
        SetupSeries(all: [PuzzleSeries(name: "Manor House", lists: [people, places]),
                          PuzzleSeries(name: "Seaside")])
    }

    @Test func noSeriesIsTheDefaultAndOffersNoLists() {
        let row = row()
        #expect(row.choice == .none)
        #expect(row.label == "None")
        #expect(row.selected == nil)
        #expect(row.problem == nil)
        #expect(row.usableLists(for: 0, in: form().draft).isEmpty)
    }

    @Test func aListUsedByAnotherCategoryIsNotOffered() {
        var row = row()
        row.choice = .existing(row.all[0].id)
        var form = form(category: "People")
        form.setCategoryName(" places", category: 1)
        #expect(row.label == "Manor House")
        #expect(row.usableLists(for: 0, in: form.draft).map(\.name) == ["People"])
        #expect(row.usableLists(for: 1, in: form.draft).map(\.name) == ["Places"])
        #expect(row.usableLists(for: 2, in: form.draft).isEmpty)
    }

    @Test func aSeriesWithNoListsOffersNone() {
        var row = row()
        row.choice = .existing(row.all[1].id)
        #expect(row.usableLists(for: 0, in: form().draft).isEmpty)
    }

    @Test func aSeriesThatIsGoneCountsAsNone() {
        var row = row()
        row.choice = .existing(row.all[0].id)
        row.all = []
        #expect(row.selected == nil)
        #expect(row.label == "None")
    }

    @Test func aNewSeriesNeedsANameNoOtherSeriesHas() {
        var row = row()
        row.choice = .new
        #expect(row.problem == .missingSeriesName)
        #expect(!row.hasContent)
        row.newName = "   "
        #expect(row.problem == .missingSeriesName)
        row.newName = " manor house "
        #expect(row.problem == .duplicateSeriesName)
        #expect(row.hasContent)
        row.newName = "Lighthouse"
        #expect(row.problem == nil)
        row.choice = .none
        #expect(row.problem == nil, "a name typed and then left behind stops nothing")
        #expect(!row.hasContent)
    }

    @Test func twoCategoriesWithOneNameStopASaveOnlyInASeries() {
        var row = row()
        var form = form(category: "People")
        form.setCategoryName(" people", category: 1)
        #expect(row.problemMessage(for: form.draft) == nil, "a puzzle in no series is saved as before")
        row.choice = .existing(row.all[0].id)
        #expect(row.problemMessage(for: form.draft)
            == "Two categories have the same name. In a series each needs its own.")
        form.setCategoryName("Places", category: 1)
        #expect(row.problemMessage(for: form.draft) == nil, "unnamed categories are not counted as the same")
        row.choice = .new
        #expect(row.problemMessage(for: form.draft) == SeriesProblem.missingSeriesName.errorDescription)
    }

    @Test func theFooterSaysWhenTheSeriesHasNoRoom() {
        let full = SeriesList(name: "Full", items: (1...PuzzleSeries.maxItemsPerList).map { "n\($0)" })
        var row = SetupSeries(all: [PuzzleSeries(name: "Roomy", lists: [people]),
                                    PuzzleSeries(name: "Packed", lists: [people, full])])
        let plain = "New names you type are added to the series when you save."
        row.choice = .existing(row.all[0].id)
        #expect(SetupWording.seriesFooter(for: row) == plain)
        row.choice = .existing(row.all[1].id)
        #expect(SetupWording.seriesFooter(for: row) == plain + " A list that already has 40 names takes no more.")
        row.choice = .new
        #expect(SetupWording.seriesFooter(for: row) == plain)
    }

    @Test func returnGoesFromTheSeriesNameToThePuzzleName() {
        #expect(SetupField.seriesName.next(categoryCount: 3, itemCount: 4) == .title)
    }
}

/// Puts the setup screen with its Series row in a real window, with a
/// saved series to read.
@MainActor
struct SetupSeriesHostedTests {
    @Test func theFormOpensWithSavedSeriesToChooseFrom() async throws {
        let container = try PuzzleStore.makeContainer(inMemory: true)
        try PuzzleStore(context: container.mainContext)
            .createSeries(named: "Wwwwwwwwwwwwwwwwwwww", lists: [SeriesList(name: "People", items: ["Ada"])])
        let scene = try #require(UIApplication.shared.connectedScenes.first as? UIWindowScene)
        let window = UIWindow(windowScene: scene)
        window.frame = CGRect(x: 0, y: 0, width: 375, height: 800)
        var draft = PuzzleDraft.blank()
        draft.title = "Trophy"
        window.rootViewController = UIHostingController(
            rootView: PuzzleSetupScreen(draft: draft, onSave: { _, _ in }, onCancel: {})
                .modelContainer(container)
                .dynamicTypeSize(.accessibility5))
        window.makeKeyAndVisible()
        defer { window.isHidden = true }
        for _ in 0..<60 where !Self.texts(in: window).contains("Trophy") {
            try await Task.sleep(for: .milliseconds(50))
        }
        #expect(Self.texts(in: window).contains("Trophy"))
    }

    private static func texts(in view: UIView) -> [String] {
        ((view as? UITextView)?.text).map { [$0] } ?? view.subviews.flatMap(texts(in:))
    }
}
