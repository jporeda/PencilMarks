// A puzzle series: a name and lists of names (people, places, things) that
// its puzzles choose from instead of typing. Pure data, no storage or UI.

import Foundation

/// Something wrong with a series or with an edit to one. `errorDescription`
/// words it for the person.
enum SeriesProblem: LocalizedError, Hashable, Sendable {
    case missingSeriesName
    /// Another series already has this name.
    case duplicateSeriesName
    /// The series with this name is archived, so the person may not see it.
    case duplicateArchivedSeriesName
    case missingListName
    case duplicateListName
    case missingItemName
    case duplicateItemName
    case missingPropertyName
    case duplicatePropertyName
    /// The list or item being edited is not in the series.
    case notFound

    var errorDescription: String? {
        switch self {
        case .missingSeriesName: "The series needs a name."
        case .duplicateSeriesName: "Another series already has that name."
        case .duplicateArchivedSeriesName: "Another series already has that name. It is in the Archive."
        case .missingListName: "The category needs a name."
        case .duplicateListName: "The series already has a category with that name."
        case .missingItemName: "The name can't be empty."
        case .duplicateItemName: "The category already has that name."
        case .missingPropertyName: "The property needs a name."
        case .duplicatePropertyName: "The category already has a property with that name."
        case .notFound: "That is not in the series any more."
        }
    }
}

/// A series: its name and its lists, as many as the person likes. Names
/// are compared ignoring case and surrounding spaces, the same way `PuzzleDraft.problems` finds duplicates.
/// Edit it through its methods, which refuse empty and duplicate names;
/// `PuzzleStore.updateSeries` saves the result.
struct PuzzleSeries: Hashable, Identifiable, Sendable {
    let id: UUID
    private(set) var name: String
    private(set) var lists: [SeriesList]

    init(id: UUID = UUID(), name: String, lists: [SeriesList] = []) {
        self.id = id
        self.name = name
        self.lists = lists
    }

    /// The list with this name, ignoring case and surrounding spaces.
    func list(named name: String) -> SeriesList? {
        lists.first { $0.name.nameKey == name.nameKey }
    }

    /// The first thing wrong with the series as a whole, or nil when it can
    /// be saved. Whether another series has the same name is checked by `PuzzleStore`.
    var problem: SeriesProblem? {
        if name.trimmed.isEmpty { return .missingSeriesName }
        if lists.contains(where: { $0.name.trimmed.isEmpty }) { return .missingListName }
        if Set(lists.map(\.name.nameKey)).count != lists.count { return .duplicateListName }
        for list in lists {
            if list.items.contains(where: { $0.trimmed.isEmpty }) { return .missingItemName }
            if Set(list.items.map(\.nameKey)).count != list.items.count { return .duplicateItemName }
        }
        return nil
    }

    // MARK: Taking in a puzzle's names

    /// Adds a saved puzzle's names: a category whose name matches no list
    /// becomes a new list, and item names a list does not have yet are added
    /// at its end. The spelling already in the series wins and nothing is
    /// reordered or removed. Empty names are skipped.
    mutating func merge(_ categories: [PuzzleCategory]) {
        for category in categories {
            let listName = category.name.trimmed
            guard !listName.isEmpty else { continue }
            let found = lists.firstIndex { $0.name.nameKey == listName.nameKey }
            if found == nil { lists.append(SeriesList(name: listName)) }
            let index = found ?? lists.count - 1
            lists[index].addItems(category.items)
        }
    }

    /// Takes in a saved puzzle's names after they were edited in place, so
    /// a corrected typo is corrected here too. `old` and `new` are the
    /// puzzle's categories before and after, compared by position, and
    /// only a name that changed does anything: a category or item left as
    /// it was never touches the series, even when the series has no such
    /// list or name (it may have been renamed or removed there on purpose).
    /// `otherPuzzles` holds the categories of the series' other puzzles.
    ///
    /// A changed name is renamed in the series, unless another puzzle of
    /// the series still uses the old one; then the new one is added. That
    /// goes for a category (its list) and for an item alike. A changed item
    /// whose category has no list does nothing. No name is ever removed.
    mutating func takeRenames(from old: [PuzzleCategory], to new: [PuzzleCategory],
                              otherPuzzles: [[PuzzleCategory]]) {
        guard old.count == new.count else { return }
        for (was, now) in zip(old, new) where was.items.count == now.items.count {
            if was.name.trimmed != now.name.trimmed {
                takeCategoryRename(from: was, to: now, otherPuzzles: otherPuzzles)
            }
            takeItemRenames(from: was, to: now, otherPuzzles: otherPuzzles)
        }
    }

    /// A category's new name: its list is renamed, or, when another puzzle
    /// still has a category with the old name, a list with the new name
    /// and the category's names is added. Nothing happens when the series
    /// already has a list with the new name, or none with the old one.
    private mutating func takeCategoryRename(from was: PuzzleCategory, to now: PuzzleCategory,
                                             otherPuzzles: [[PuzzleCategory]]) {
        let newName = now.name.trimmed
        guard !newName.isEmpty, let index = lists.firstIndex(where: { $0.name.nameKey == was.name.nameKey }) else {
            return
        }
        if was.name.nameKey == newName.nameKey {
            lists[index].name = newName
            return
        }
        guard list(named: newName) == nil else { return }
        let usedElsewhere = otherPuzzles.joined().contains { $0.name.nameKey == was.name.nameKey }
        if usedElsewhere {
            let old = lists[index]
            merge([now])
            // The corrected name keeps what was filled in under the old one.
            lists[lists.count - 1].copyProperties(from: old)
        } else {
            lists[index].name = newName
        }
    }

    /// A category's changed items, in the list with the category's name.
    private mutating func takeItemRenames(from was: PuzzleCategory, to now: PuzzleCategory,
                                          otherPuzzles: [[PuzzleCategory]]) {
        guard let index = lists.firstIndex(where: { $0.name.nameKey == now.name.nameKey }) else { return }
        let listKey = lists[index].name.nameKey
        let usedElsewhere = Set(otherPuzzles.joined()
            .filter { $0.name.nameKey == listKey }
            .flatMap(\.items).map(\.nameKey))
        let stillUsedHere = Set(now.items.map(\.nameKey))
        for (oldItem, newItem) in zip(was.items, now.items) where oldItem.trimmed != newItem.trimmed {
            let name = newItem.trimmed
            guard !name.isEmpty else { continue }
            let place = lists[index].index(ofItem: oldItem)
            let clash = lists[index].index(ofItem: name)
            let isInUse = oldItem.nameKey != name.nameKey
                && (stillUsedHere.contains(oldItem.nameKey) || usedElsewhere.contains(oldItem.nameKey))
            if let place, clash == nil || clash == place, !isInUse {
                lists[index].replaceItem(at: place, with: name)
            } else if clash == nil {
                lists[index].addItems([name])
            }
        }
    }

    // MARK: Editing

    /// Renames the series. The name is trimmed and may not be empty.
    mutating func rename(to newName: String) throws {
        guard !newName.trimmed.isEmpty else { throw SeriesProblem.missingSeriesName }
        name = newName.trimmed
    }

    /// Adds an empty list at the end and returns its id.
    @discardableResult
    mutating func addList(named name: String) throws -> SeriesList.ID {
        try addList(SeriesList(name: name))
    }

    /// Adds a list that may already have items, at the end, and returns its id.
    @discardableResult
    mutating func addList(_ list: SeriesList) throws -> SeriesList.ID {
        var list = list
        list.name = try checkedListName(list.name, replacing: nil)
        lists.append(list)
        return list.id
    }

    /// What stops a list having this name, or nil when it can: a new one,
    /// or the one with the id given.
    func problemWithList(named name: String, replacing id: SeriesList.ID? = nil) -> SeriesProblem? {
        do {
            _ = try checkedListName(name, replacing: lists.firstIndex { $0.id == id })
            return nil
        } catch {
            return error
        }
    }

    /// Renames a list. Changing only the capitals of its own name is allowed.
    mutating func renameList(_ id: SeriesList.ID, to name: String) throws {
        let index = try listIndex(id)
        lists[index].name = try checkedListName(name, replacing: index)
    }

    /// Edits the names of the list with this id.
    mutating func editList(_ id: SeriesList.ID, _ edit: (inout SeriesList) throws -> Void) throws {
        try edit(&lists[try listIndex(id)])
    }

    /// Removes a list and every name in it.
    mutating func removeList(_ id: SeriesList.ID) throws {
        lists.remove(at: try listIndex(id))
    }

    /// Adds a name at the end of a list, with the icon its name suggests unless given one.
    mutating func addItem(_ name: String, icon: ItemIcon? = nil, to id: SeriesList.ID) throws {
        try lists[try listIndex(id)].addItem(name, icon: icon)
    }

    /// Changes the name at a position in a list, and its icon when given one.
    mutating func renameItem(at item: Int, in id: SeriesList.ID, to name: String, icon: ItemIcon? = nil) throws {
        try lists[try listIndex(id)].changeItem(at: item, to: name, icon: icon)
    }

    /// Removes the name at a position in a list.
    mutating func removeItem(at item: Int, in id: SeriesList.ID) throws {
        try lists[try listIndex(id)].removeItem(at: item)
    }

    private func listIndex(_ id: SeriesList.ID) throws -> Int {
        guard let index = lists.firstIndex(where: { $0.id == id }) else { throw SeriesProblem.notFound }
        return index
    }

    /// A list name trimmed, refused when empty or when a list other than
    /// the one at `own` already has it.
    private func checkedListName(_ name: String, replacing own: Int?) throws(SeriesProblem) -> String {
        guard !name.trimmed.isEmpty else { throw .missingListName }
        let taken = lists.enumerated().contains { $0.offset != own && $0.element.name.nameKey == name.nameKey }
        if taken { throw .duplicateListName }
        return name.trimmed
    }
}

extension String {
    /// The form names are compared in: trimmed and lowercased.
    var nameKey: String { trimmed.lowercased() }
}
