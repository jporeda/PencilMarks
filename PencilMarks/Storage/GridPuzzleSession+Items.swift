// The items of an open puzzle as it shows them: what its series says, with
// this puzzle's own changes laid over it. The series is never changed.

import Foundation

extension GridPuzzleSession {
    /// The puzzle's series; nil for a puzzle in none. Throws when it can't be read.
    func readSeries() throws -> PuzzleSeries? {
        try PuzzleStore(context: context).series(for: record)?.series()
    }

    /// One of the puzzle's categories with its icons and values here.
    func list(ofCategory index: Int, in series: PuzzleSeries?) -> SeriesList {
        itemEdits.list(for: index, definition.categories[index], in: series)
    }

    /// Whether the series has properties for an item, or why there are none to show.
    func properties(of ref: ItemRef, in series: PuzzleSeries?) -> NameProperties {
        let category = definition.categories[ref.category].name
        let own = itemEdits.seriesList(for: ref.category, named: category, in: series)
        return NameProperties(item: itemEdits.seriesName(of: ref, named: definition.name(of: ref), in: own),
                              category: own?.name ?? category, series: series, puzzleFrom: record.createdAt)
    }

    /// The icons of a category the series has, and those chosen in this puzzle.
    func icons(in series: PuzzleSeries?) -> [ItemRef: ItemIcon] {
        var icons: [ItemRef: ItemIcon] = [:]
        for (index, category) in definition.categories.enumerated() {
            let isInSeries = itemEdits.seriesList(for: index, named: category.name, in: series) != nil
            let list = list(ofCategory: index, in: series)
            for (item, name) in category.items.enumerated() {
                let ref = ItemRef(category: index, item: item)
                if isInSeries || itemEdits.items[ref]?.icon != nil { icons[ref] = list.icon(for: name) }
            }
        }
        return icons
    }

    /// Changes one item in this puzzle only. Returns what is wrong, or nil when it was done.
    func changeItem(_ ref: ItemRef, to name: String, icon: ItemIcon, values: [ItemProperty.ID: String],
                    in series: PuzzleSeries?) -> String? {
        asOneSave {
            guard canChange() else { return lock?.message }
            let list = list(ofCategory: ref.category, in: series)
            // The list knows what is wrong with a name.
            do {
                var renamed = list
                try renamed.changeItem(at: ref.item, to: name)
            } catch {
                return error.localizedDescription
            }
            var draft = PuzzleDraft(title: title, definition: definition)
            draft.categories[ref.category].items[ref.item] = name
            guard definition.renamed(from: draft) != nil else { return "This name can't be used here." }
            var edits = itemEdits
            edits.change(ref, named: definition.name(of: ref), icon: icon, values: values, in: list)
            setItemEdits(edits)
            if name.trimmed != definition.name(of: ref) { setNames(from: draft) }
            return nil
        }
    }
}
