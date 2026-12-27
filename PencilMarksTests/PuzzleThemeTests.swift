// The themes can name every size of puzzle, and a made puzzle's ordered
// category is evenly stepped.

import Foundation
import Testing
@testable import PencilMarks

/// "7 am" is 7, "noon" is 12, "3 pm" is 15, "$25" is 25.
private func value(of label: String) -> Int? {
    if label == "noon" { return 12 }
    guard let number = Int(label.filter(\.isNumber)) else { return nil }
    if label.hasSuffix(" am") { return number % 12 }
    if label.hasSuffix(" pm") { return number % 12 + 12 }
    return number
}

struct PuzzleThemeTests {
    @Test func theBankHasThemesWithTheirOwnIds() {
        #expect(!ThemeBank.all.isEmpty)
        #expect(Set(ThemeBank.all.map(\.id)).count == ThemeBank.all.count)
        #expect(ThemeBank.all.allSatisfy { ThemeBank.theme(id: $0.id) == $0 })
        #expect(ThemeBank.theme(id: "no-such-theme") == nil)
    }

    @Test(arguments: ThemeBank.all)
    func canNameEverySize(theme: PuzzleTheme) {
        #expect(theme.problems == [])
        #expect(theme.titles.count >= 3 && theme.others.count >= 4 && !theme.ordered.isEmpty)
        let categories = [theme.lead] + theme.others
        #expect(categories.allSatisfy { $0.items.count >= 8 })
        var names = theme.titles + categories.map(\.name) + theme.ordered.map(\.name)
        names += categories.flatMap(\.items)
        for scale in theme.ordered.map(\.scale) {
            for start in scale.starts {
                for step in scale.steps {
                    let labels = scale.labels(count: 8, start: start, step: step)
                    #expect(labels.count == 8 && Set(labels).count == 8)
                    names += labels
                    if scale.kind == .clock { #expect(start >= 1 && start + 7 * step <= 23) }
                }
            }
        }
        #expect(names.filter { !(1...20).contains($0.count) || $0 != $0.trimmed } == [])
        let items = categories.flatMap(\.items).map { $0.lowercased() }
        #expect(Set(items).count == items.count, "an item name is used twice")
    }

    @Test func aThemeWithALongTitleIsReported() throws {
        let good = try #require(ThemeBank.all.first)
        let bad = PuzzleTheme(id: good.id, titles: good.titles + [String(repeating: "x", count: 21)],
                              entityPlural: good.entityPlural, lead: good.lead,
                              others: good.others, ordered: good.ordered)
        #expect(!bad.problems.isEmpty)
    }

    @Test func clockLabelsCrossNoonCorrectly() {
        let clock = OrderedScale(kind: .clock, starts: [11], steps: [1], unit: ("hour", "hours"))
        #expect(clock.labels(count: 3, start: 11, step: 1) == ["11 am", "noon", "1 pm"])
    }

    @Test func hourGapsAreInWordsAndOthersInDigits() {
        let clock = OrderedScale(kind: .clock, starts: [8], steps: [1], unit: ("hour", "hours"))
        #expect(clock.gapText(steps: 1, step: 1) == "one hour")
        #expect(clock.gapText(steps: 3, step: 1) == "three hours")
        #expect(clock.gapText(steps: 5, step: 2) == "ten hours")
        #expect(clock.gapText(steps: 7, step: 2) == "14 hours")
        let money = OrderedScale(kind: .number(prefix: "$", suffix: ""), starts: [10], steps: [5], unit: nil)
        #expect(money.labels(count: 3, start: 10, step: 5) == ["$10", "$15", "$20"])
        #expect(money.gapText(steps: 2, step: 5) == "$10")
        let points = OrderedScale(kind: .number(prefix: "", suffix: " points"), starts: [10], steps: [5],
                                  unit: ("point", "points"))
        #expect(points.gapText(steps: 2, step: 5) == "10 points")
        let miles = OrderedScale(kind: .number(prefix: "", suffix: " miles"), starts: [2], steps: [1],
                                 unit: ("mile", "miles"))
        #expect(miles.gapText(steps: 1, step: 1) == "1 mile")
    }

    @Test(arguments: generatorSweep)
    func theOrderedCategoryIsLastAndEvenlyStepped(request: GeneratorRequest) async throws {
        let puzzle = try await SweepPuzzles.shared.puzzle(request)
        let theme = try #require(ThemeBank.theme(id: puzzle.themeID ?? ""))
        let categories = puzzle.draft.categories
        let orderedNames = Set(theme.ordered.map(\.name))
        #expect(categories.filter { orderedNames.contains($0.name) }.count == 1)
        let last = try #require(categories.last)
        #expect(orderedNames.contains(last.name))
        let values = last.items.compactMap(value(of:))
        try #require(values.count == request.itemCount, "\(last.items)")
        let steps = Set(zip(values, values.dropFirst()).map { $1 - $0 })
        #expect(steps.count == 1 && (steps.first ?? 0) > 0, "\(last.items)")
        #expect(categories.first?.name == theme.lead.name)
    }

    /// Items are listed in the theme's own order, so their order gives nothing away.
    @Test(arguments: generatorSweep)
    func namedItemsKeepTheThemesOrder(request: GeneratorRequest) async throws {
        let puzzle = try await SweepPuzzles.shared.puzzle(request)
        let theme = try #require(ThemeBank.theme(id: puzzle.themeID ?? ""))
        for category in puzzle.draft.categories.dropLast() {
            let bank = try #require(([theme.lead] + theme.others).first { $0.name == category.name })
            let places = category.items.compactMap { bank.items.firstIndex(of: $0) }
            #expect(places.count == category.items.count && places == places.sorted(), "\(category.items)")
        }
    }
}
