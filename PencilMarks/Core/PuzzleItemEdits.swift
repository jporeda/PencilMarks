// One puzzle's own changes to its items: its series keeps its own. Pure data, no storage or UI.

import Foundation

/// The changes of a puzzle, laid over its series whenever an item is shown.
/// What wasn't changed here still follows the series.
struct PuzzleItemEdits: Codable, Hashable, Sendable {
    /// The changes to one item.
    struct Item: Codable, Hashable, Sendable {
        /// What the series calls an item that got another name here.
        var seriesName: String?
        var icon: ItemIcon?
        /// Values by the property's `key`. An empty one was cleared here.
        var values: [String: String] = [:]
    }

    /// What the series calls a category that got another name here, by its place in the puzzle.
    private(set) var categoryNames: [Int: String] = [:]
    private(set) var items: [ItemRef: Item] = [:]

    var isEmpty: Bool { categoryNames.isEmpty && items.isEmpty }

    /// Remembers what the series calls the names that changed.
    mutating func noteNewNames(from old: [PuzzleCategory], to new: [PuzzleCategory]) {
        for (index, (was, now)) in zip(old, new).enumerated() {
            if was.name != now.name, categoryNames[index] == nil { categoryNames[index] = was.name }
            for (item, (before, after)) in zip(was.items, now.items).enumerated() where before != after {
                let ref = ItemRef(category: index, item: item)
                if items[ref]?.seriesName == nil { items[ref, default: Item()].seriesName = before }
            }
        }
    }

    /// Keeps an icon and the values that differ from what `list` shows for an item.
    mutating func change(_ ref: ItemRef, named name: String, icon: ItemIcon, values: [ItemProperty.ID: String], in list: SeriesList) {
        var item = items[ref] ?? Item()
        if icon != list.icon(for: name) { item.icon = icon }
        for (id, value) in values where value.onOneLine != list.value(of: id, for: name) ?? "" {
            item.values[id.uuidString] = value.onOneLine
        }
        items[ref] = item == Item() ? nil : item
    }

    /// The series' category for one of the puzzle's: by the name it has here, or had before.
    func seriesList(for index: Int, named name: String, in series: PuzzleSeries?) -> SeriesList? {
        series?.list(named: name) ?? categoryNames[index].flatMap { series?.list(named: $0) }
    }

    /// What the series calls an item: the name it has here, or had before when only that one is there.
    func seriesName(of ref: ItemRef, named name: String, in list: SeriesList?) -> String {
        guard let list, list.index(ofItem: name) == nil, let before = items[ref]?.seriesName,
              list.index(ofItem: before) != nil else { return name }
        return before
    }

    /// A category as this puzzle shows it: its own items, with their icons and values.
    func list(for index: Int, _ category: PuzzleCategory, in series: PuzzleSeries?) -> SeriesList {
        let own = seriesList(for: index, named: category.name, in: series)
        return SeriesList(of: category, from: own) { item, name in
            let ref = ItemRef(category: index, item: item)
            return (seriesName(of: ref, named: name, in: own), items[ref])
        }
    }
}

private extension String {
    /// As values are kept: without spaces around it or line breaks.
    var onOneLine: String { split(whereSeparator: \.isNewline).joined(separator: " ").trimmed }
}
