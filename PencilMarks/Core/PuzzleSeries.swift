// A puzzle series: a name and lists of names (people, places, things) that
// its puzzles choose from instead of typing. Pure data, no storage or UI.

import Foundation

/// One list of a series (for example "People") and the names in it. A list
/// may hold more names than one puzzle uses.
struct SeriesList: Codable, Hashable, Identifiable, Sendable {
    var id: UUID
    var name: String
    var items: [String]

    init(id: UUID = UUID(), name: String, items: [String] = []) {
        self.id = id
        self.name = name
        self.items = items
    }

    /// Where a name is in the list, ignoring case and surrounding spaces.
    func index(ofItem name: String) -> Int? {
        items.firstIndex { $0.nameKey == name.nameKey }
    }
}

/// Something wrong with a series or with an edit to one. `errorDescription`
/// words it for the person.
enum SeriesProblem: LocalizedError, Hashable, Sendable {
    case missingSeriesName
    /// Another series already has this name.
    case duplicateSeriesName
    case missingListName
    case duplicateListName
    case missingItemName
    case duplicateItemName
    case tooManyLists
    case tooManyItems
    /// The list or item being edited is not in the series.
    case notFound

    var errorDescription: String? {
        switch self {
        case .missingSeriesName: "The series needs a name."
        case .duplicateSeriesName: "Another series already has that name."
        case .missingListName: "The list needs a name."
        case .duplicateListName: "The series already has a list with that name."
        case .missingItemName: "The name can't be empty."
        case .duplicateItemName: "The list already has that name."
        case .tooManyLists: "A series can have up to \(PuzzleSeries.maxLists) lists."
        case .tooManyItems: "A list can have up to \(PuzzleSeries.maxItemsPerList) names."
        case .notFound: "That is not in the series any more."
        }
    }
}

/// A series: its name and its lists. Names are compared ignoring case and
/// surrounding spaces, the same way `PuzzleDraft.problems` finds duplicates.
/// Edit it through its methods, which refuse empty and duplicate names;
/// `PuzzleStore.updateSeries` saves the result.
struct PuzzleSeries: Hashable, Identifiable, Sendable {
    let id: UUID
    private(set) var name: String
    private(set) var lists: [SeriesList]

    /// The most lists a series may have.
    static let maxLists = 12
    /// The most names one list may have.
    static let maxItemsPerList = 40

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
        if lists.count > Self.maxLists { return .tooManyLists }
        if lists.contains(where: { $0.name.trimmed.isEmpty }) { return .missingListName }
        if Set(lists.map(\.name.nameKey)).count != lists.count { return .duplicateListName }
        for list in lists {
            if list.items.count > Self.maxItemsPerList { return .tooManyItems }
            if list.items.contains(where: { $0.trimmed.isEmpty }) { return .missingItemName }
            if Set(list.items.map(\.nameKey)).count != list.items.count { return .duplicateItemName }
        }
        return nil
    }

    // MARK: Taking in a puzzle's names

    /// Adds a saved puzzle's names: a category whose name matches no list
    /// becomes a new list, and item names a list does not have yet are added
    /// at its end. The spelling already in the series wins and nothing is
    /// reordered or removed. Empty names are skipped, and so is whatever
    /// would go past `maxLists` or `maxItemsPerList`.
    mutating func merge(_ categories: [PuzzleCategory]) {
        for category in categories {
            let listName = category.name.trimmed
            guard !listName.isEmpty else { continue }
            var index = lists.firstIndex { $0.name.nameKey == listName.nameKey }
            if index == nil, lists.count < Self.maxLists {
                lists.append(SeriesList(name: listName))
                index = lists.count - 1
            }
            guard let index else { continue }
            for item in category.items.map(\.trimmed) {
                let isNew = !item.isEmpty && lists[index].index(ofItem: item) == nil
                if isNew, lists[index].items.count < Self.maxItemsPerList {
                    lists[index].items.append(item)
                }
            }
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
            merge([now])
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
                lists[index].items[place] = name
            } else if clash == nil, lists[index].items.count < Self.maxItemsPerList {
                lists[index].items.append(name)
            }
        }
    }

    /// True when a list has as many names as it may, so `merge` adds no more to it.
    var hasFullList: Bool { lists.contains { $0.items.count >= Self.maxItemsPerList } }

    /// True when the series has as many lists as it may, so `merge` makes no more.
    var hasEveryList: Bool { lists.count >= Self.maxLists }

    // MARK: Editing

    /// Renames the series. The name is trimmed and may not be empty.
    mutating func rename(to newName: String) throws {
        guard !newName.trimmed.isEmpty else { throw SeriesProblem.missingSeriesName }
        name = newName.trimmed
    }

    /// Adds an empty list at the end and returns its id.
    @discardableResult
    mutating func addList(named name: String) throws -> SeriesList.ID {
        guard lists.count < Self.maxLists else { throw SeriesProblem.tooManyLists }
        let list = SeriesList(name: try checkedListName(name, replacing: nil))
        lists.append(list)
        return list.id
    }

    /// Renames a list. Changing only the capitals of its own name is allowed.
    mutating func renameList(_ id: SeriesList.ID, to name: String) throws {
        let index = try listIndex(id)
        lists[index].name = try checkedListName(name, replacing: index)
    }

    /// Removes a list and every name in it.
    mutating func removeList(_ id: SeriesList.ID) throws {
        lists.remove(at: try listIndex(id))
    }

    /// Adds a name at the end of a list.
    mutating func addItem(_ name: String, to id: SeriesList.ID) throws {
        let index = try listIndex(id)
        guard lists[index].items.count < Self.maxItemsPerList else { throw SeriesProblem.tooManyItems }
        lists[index].items.append(try checkedItemName(name, in: lists[index], replacing: nil))
    }

    /// Renames the name at a position in a list. Changing only its capitals is allowed.
    mutating func renameItem(at item: Int, in id: SeriesList.ID, to name: String) throws {
        let index = try listIndex(id)
        guard lists[index].items.indices.contains(item) else { throw SeriesProblem.notFound }
        lists[index].items[item] = try checkedItemName(name, in: lists[index], replacing: item)
    }

    /// Removes the name at a position in a list.
    mutating func removeItem(at item: Int, in id: SeriesList.ID) throws {
        let index = try listIndex(id)
        guard lists[index].items.indices.contains(item) else { throw SeriesProblem.notFound }
        lists[index].items.remove(at: item)
    }

    private func listIndex(_ id: SeriesList.ID) throws -> Int {
        guard let index = lists.firstIndex(where: { $0.id == id }) else { throw SeriesProblem.notFound }
        return index
    }

    /// A list name trimmed, refused when empty or when a list other than
    /// the one at `own` already has it.
    private func checkedListName(_ name: String, replacing own: Int?) throws -> String {
        guard !name.trimmed.isEmpty else { throw SeriesProblem.missingListName }
        let taken = lists.enumerated().contains { $0.offset != own && $0.element.name.nameKey == name.nameKey }
        if taken { throw SeriesProblem.duplicateListName }
        return name.trimmed
    }

    /// An item name trimmed, refused when empty or when a position other
    /// than `own` in the list already has it.
    private func checkedItemName(_ name: String, in list: SeriesList, replacing own: Int?) throws -> String {
        guard !name.trimmed.isEmpty else { throw SeriesProblem.missingItemName }
        if let found = list.index(ofItem: name), found != own { throw SeriesProblem.duplicateItemName }
        return name.trimmed
    }
}

extension String {
    /// The form names are compared in: trimmed and lowercased.
    var nameKey: String { trimmed.lowercased() }
}
