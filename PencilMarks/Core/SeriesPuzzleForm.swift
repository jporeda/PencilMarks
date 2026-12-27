// The choices for making a puzzle from a series: which of its categories,
// and how many items of each. Pure data, no storage or UI.

import Foundation

/// What a person has chosen to make from a series. The seed decides which
/// items are used, the level and the clues.
struct SeriesPuzzleForm: Equatable, Sendable {
    let series: PuzzleSeries
    /// Starts with the first categories that have enough items, up to four.
    private(set) var chosen: Set<SeriesList.ID>
    /// Kept inside `itemCountRange` as categories are chosen.
    var itemCount = 4

    init(series: PuzzleSeries) {
        self.series = series
        chosen = Set(Self.usableLists(of: series).prefix(4).map(\.id))
        clampItemCount()
    }

    /// Why the app can't make a puzzle from this series yet, or nil when it can.
    static func whatIsMissing(in series: PuzzleSeries) -> String? {
        let categories = GridDefinition.categoryCountRange.lowerBound
        let items = GridDefinition.itemCountRange.lowerBound
        let ready = usableLists(of: series).count
        guard ready < categories else { return nil }
        return "Needs at least \(categories) categories with \(items) or more items each. "
            + "This series has \(ready == 0 ? "none" : String(ready)) so far."
    }

    /// Whether a category has enough items for the smallest puzzle.
    static func isUsable(_ list: SeriesList) -> Bool {
        list.items.count >= GridDefinition.itemCountRange.lowerBound
    }

    /// Whether a category can be ticked or unticked now.
    func canToggle(_ list: SeriesList) -> Bool {
        chosen.contains(list.id)
            || (Self.isUsable(list) && chosen.count < GridDefinition.categoryCountRange.upperBound)
    }

    mutating func toggle(_ list: SeriesList) {
        guard canToggle(list) else { return }
        if chosen.remove(list.id) == nil { chosen.insert(list.id) }
        clampItemCount()
    }

    /// As many items as the shortest chosen category has, within what a puzzle can hold.
    var itemCountRange: ClosedRange<Int> {
        let limits = GridDefinition.itemCountRange
        let shortest = chosenLists.map(\.items.count).min() ?? limits.upperBound
        return limits.lowerBound...min(max(shortest, limits.lowerBound), limits.upperBound)
    }

    /// Why no more items can be chosen, or nil while a puzzle could hold
    /// no more anyway. Names the chosen category with the fewest.
    var itemLimitText: String? {
        let most = itemCountRange.upperBound
        guard most < GridDefinition.itemCountRange.upperBound,
              let shortest = chosenLists.first(where: { $0.items.count == most }) else { return nil }
        return "\(shortest.name) has \(shortest.itemCountText), so \(most) is the most."
    }

    /// Why no other category can be ticked, or nil when one can or there is none.
    var categoryLimitText: String? {
        let most = GridDefinition.categoryCountRange.upperBound
        let hasOthers = Self.usableLists(of: series).contains { !chosen.contains($0.id) }
        guard chosen.count == most, hasOthers else { return nil }
        return "\(most) is the most. Untick one to choose another."
    }

    var isReady: Bool { GridDefinition.categoryCountRange.contains(chosen.count) }

    /// A request the generator accepts when `isReady`. The level is easy or
    /// hard: medium needs clues about order, which a series can't give.
    func request(seed: UInt64) -> SeriesGeneratorRequest {
        var random = SeededRandom(seed: seed)
        let levels = [PuzzleDifficulty.easy, .hard].filter { PuzzleGenerator.canMake($0, itemCount: itemCount) }
        return SeriesGeneratorRequest(title: series.name, lists: chosenLists, itemCount: itemCount,
                                      difficulty: levels[random.below(levels.count)], seed: seed)
    }

    /// The chosen categories in the series' order.
    private var chosenLists: [SeriesList] { series.lists.filter { chosen.contains($0.id) } }

    private static func usableLists(of series: PuzzleSeries) -> [SeriesList] {
        series.lists.filter(isUsable)
    }

    private mutating func clampItemCount() {
        itemCount = min(max(itemCount, itemCountRange.lowerBound), itemCountRange.upperBound)
    }
}
