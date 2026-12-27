// How a puzzle being set up takes names from a series list, and what a
// picker needs to know about the choices already made.

import Foundation

extension PuzzleDraft {
    /// Moves a category from one series list to another, or to none. The
    /// names it took from `old` are blanked unless `new` has them too, so
    /// one list's names are never saved into another; other names typed
    /// stay. The category takes `new`'s name; with no new list it loses
    /// `old`'s, and a name of its own stays.
    mutating func move(category: Int, from old: SeriesList?, to new: SeriesList?) {
        guard categories.indices.contains(category) else { return }
        if let old {
            for (index, item) in categories[category].items.enumerated()
            where old.index(ofItem: item) != nil && new?.index(ofItem: item) == nil {
                categories[category].items[index] = ""
            }
        }
        if let new {
            categories[category].name = new.name
        } else if old != nil {
            categories[category].name = ""
        }
    }

    /// Fills a category from a series list: the category takes the list's
    /// name, and its item slots take the chosen names in the list's order
    /// and spelling. Slots left over are blank; chosen names beyond the
    /// slots, or not in the list, are left out. The number of slots does
    /// not change. Does nothing when there is no such category.
    mutating func fill(category: Int, from list: SeriesList, choosing chosen: Set<String>) {
        guard categories.indices.contains(category) else { return }
        let slots = categories[category].items.count
        let keys = Set(chosen.map(\.nameKey))
        var names = Array(list.items.filter { keys.contains($0.nameKey) }.prefix(slots))
        names += Array(repeating: "", count: slots - names.count)
        categories[category].name = list.name
        categories[category].items = names
    }

    /// The list a category is using: the one with the category's name.
    func list(for category: Int, in series: PuzzleSeries) -> SeriesList? {
        guard categories.indices.contains(category),
              !categories[category].name.trimmed.isEmpty else { return nil }
        return series.list(named: categories[category].name)
    }

    /// The lists already used by the draft's other categories, so a picker
    /// for `category` can show them as taken.
    func listsUsedElsewhere(than category: Int, in series: PuzzleSeries) -> Set<SeriesList.ID> {
        Set(categories.indices
            .filter { $0 != category }
            .compactMap { list(for: $0, in: series)?.id })
    }

    /// The names of a list that are in a category's item slots now, in the
    /// list's spelling, for ticking in a picker. Passing them back to
    /// `fill(category:from:choosing:)` keeps the same names.
    func chosenItems(of list: SeriesList, in category: Int) -> Set<String> {
        guard categories.indices.contains(category) else { return [] }
        let keys = Set(categories[category].items.map(\.nameKey))
        return Set(list.items.filter { keys.contains($0.nameKey) })
    }
}
