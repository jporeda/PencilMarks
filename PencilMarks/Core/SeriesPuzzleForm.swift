// The choices for making a puzzle from a series: which of its categories,
// and how many items of each. Pure data, no storage or UI.

import Foundation

/// What a person has chosen to make from a series. The seed decides which
/// items are used, the level and the clues.
struct SeriesPuzzleForm: Equatable, Sendable {
    let series: PuzzleSeries
    /// Starts with the first categories that have enough items, up to four.
    private(set) var chosen: Set<SeriesList.ID>
    /// The items the person picked in each category, by `nameKey`. The other
    /// places are filled at random. Kept while a category is not chosen.
    private var picked: [SeriesList.ID: Set<String>] = [:]
    /// Kept inside `itemCountRange` as categories and items are chosen.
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
            || (list.items.count >= itemsNeeded && chosen.count < GridDefinition.categoryCountRange.upperBound)
    }

    mutating func toggle(_ list: SeriesList) {
        guard canToggle(list) else { return }
        if chosen.remove(list.id) == nil { chosen.insert(list.id) }
        clampItemCount()
    }

    /// How many items a category needs to be chosen: what the smallest puzzle
    /// takes, or as many as are picked in another category.
    var itemsNeeded: Int { itemCountRange.lowerBound }

    /// At least as many as are picked in any chosen category, and at most as
    /// many as the shortest one has, within what a puzzle can hold.
    var itemCountRange: ClosedRange<Int> {
        let limits = GridDefinition.itemCountRange
        let shortest = chosenLists.map(\.items.count).min() ?? limits.upperBound
        let least = max(limits.lowerBound, chosenLists.map { pickedItems(in: $0).count }.max() ?? 0)
        return least...min(max(shortest, least), limits.upperBound)
    }

    // MARK: Picking items

    func pickedItems(in list: SeriesList) -> [String] {
        let keys = picked[list.id] ?? []
        return list.items.filter { keys.contains($0.nameKey) }
    }

    func isPicked(_ item: String, in list: SeriesList) -> Bool { picked[list.id]?.contains(item.nameKey) ?? false }

    /// Whether an item can be picked or let go now.
    func canPick(_ item: String, in list: SeriesList) -> Bool {
        isPicked(item, in: list) || pickedItems(in: list).count < itemCountRange.upperBound
    }

    /// Picks an item or lets it go. The puzzle grows when it has no place left for one.
    mutating func pick(_ item: String, in list: SeriesList) {
        guard canPick(item, in: list) else { return }
        if picked[list.id, default: []].remove(item.nameKey) == nil { picked[list.id, default: []].insert(item.nameKey) }
        clampItemCount()
    }

    /// Lets every item of a category go, so all are random.
    mutating func pickNone(in list: SeriesList) { picked[list.id] = nil }

    /// What a category brings, such as "Ada, Ben and 2 at random".
    func itemsText(for list: SeriesList) -> String {
        let names = pickedItems(in: list)
        let rest = itemCount - names.count
        if list.items.count == itemCount { return "All \(itemCount)" }
        if names.isEmpty { return "\(itemCount) at random" }
        guard rest > 0 else { return OrganizeWording.list(names) }
        // Never split over two lines: "and 2" alone reads as two more people.
        return names.joined(separator: ", ") + " " + "and \(rest) at random".replacing(" ", with: "\u{a0}")
    }

    /// The chosen category after this one, or nil for the last.
    func list(after list: SeriesList) -> SeriesList? {
        chosenLists.firstIndex(of: list).flatMap { chosenLists.dropFirst($0 + 1).first }
    }

    // MARK: Making

    /// Why no more items can be chosen, or nil while a puzzle could hold
    /// no more anyway. Names the chosen category with the fewest.
    var itemLimitText: String? {
        let most = itemCountRange.upperBound
        guard most < GridDefinition.itemCountRange.upperBound,
              let shortest = chosenLists.first(where: { $0.items.count == most }) else { return nil }
        return "\(shortest.name) has \(shortest.itemCountText), so \(most) is the most."
    }

    /// How many items of a category can be picked, or nil when all of them can.
    func pickLimitText(for list: SeriesList) -> String? {
        let most = itemCountRange.upperBound
        return list.items.count > most ? "You can pick up to \(most) from \(list.name)." : nil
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
        let lists = chosenLists.map { list -> SeriesList in
            let names = pickedItems(in: list)
            guard !names.isEmpty else { return list }
            // The picked ones and as many others as there is room for, in the category's order.
            let others = list.items.filter { !names.contains($0) }
            let filling = random.shuffledIndices(others.count).prefix(itemCount - names.count).map { others[$0] }
            let used = Set(names + filling)
            return SeriesList(id: list.id, name: list.name, items: list.items.filter(used.contains))
        }
        return SeriesGeneratorRequest(title: series.name, lists: lists, itemCount: itemCount,
                                      difficulty: levels[random.below(levels.count)], seed: seed)
    }

    /// The chosen categories in the series' order.
    var chosenLists: [SeriesList] { series.lists.filter { chosen.contains($0.id) } }

    private static func usableLists(of series: PuzzleSeries) -> [SeriesList] {
        series.lists.filter(isUsable)
    }

    private mutating func clampItemCount() {
        itemCount = min(max(itemCount, itemCountRange.lowerBound), itemCountRange.upperBound)
    }
}
