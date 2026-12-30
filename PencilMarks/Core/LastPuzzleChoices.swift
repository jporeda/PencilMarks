// "Same as the last puzzle": the categories and items of the newest puzzle
// in a series, as far as the series still has them. Pure rules.

import Foundation

/// The categories of a series' newest puzzle that a new puzzle can take over as they are.
struct LastPuzzleChoices: Hashable, Sendable {
    /// One category of the last puzzle that the series still has, with every one of its items.
    struct Choice: Hashable, Identifiable, Sendable {
        let list: SeriesList
        /// The puzzle's items, as the series spells them.
        let items: [String]
        var id: SeriesList.ID { list.id }
    }

    /// The last puzzle's name.
    let title: String
    let choices: [Choice]

    /// `categories` are the newest puzzle's, by the date it was made. A category the series
    /// has no more, or one with an item that is gone from it, is not a choice: nothing is
    /// made up for what is missing.
    init(title: String, categories: [PuzzleCategory], in series: PuzzleSeries) {
        self.title = title
        choices = categories.compactMap { category in
            guard let list = series.list(named: category.name) else { return nil }
            let items = category.items.compactMap { item in list.index(ofItem: item).map { list.items[$0] } }
            return items.count == category.items.count ? Choice(list: list, items: items) : nil
        }
    }

    /// The choices a puzzle can still take: not in it yet, and with its number of items.
    func offered(to work: GuidedImport) -> [Choice] {
        choices.filter { work.canUse($0.items, of: $0.list) }
    }

    /// The last puzzle's items of a category, for "Same 4 as" on its page; nil when it isn't a choice.
    func items(ofListNamed name: String) -> [String]? {
        choices.first { $0.list.name.nameKey == name.nameKey }?.items
    }

    /// "Use All 4" while every choice can be taken, "Use Rest" for those not in yet; nil with none.
    func buttonTitle(for work: GuidedImport) -> String? {
        let offered = offered(to: work)
        if offered.isEmpty { return nil }
        return offered.count == choices.count ? "Use All \(offered.count)" : "Use Rest"
    }
}

extension GuidedImport {
    /// Puts every category of the last puzzle that can still be taken in this one, with the
    /// same items. Answers how many were added.
    @discardableResult
    mutating func use(_ last: LastPuzzleChoices) -> Int {
        last.choices.count { use($0.items, of: $0.list) != nil }
    }
}
