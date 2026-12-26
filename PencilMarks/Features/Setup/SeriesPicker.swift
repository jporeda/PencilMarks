// What is ticked in the "Choose from Series" picker for one category: the
// names of one series list, plus names already typed that no list of the
// series has. No views here.

import Foundation

/// The ticks for one category and one series list. At most `limit` names
/// can be ticked, the number of item slots the category has.
struct SeriesPicker: Equatable {
    let list: SeriesList
    /// The number of item slots in the category.
    let limit: Int
    /// Names typed in the category that no list of the series has, in slot
    /// order. They start ticked so choosing from the list never loses them.
    let extras: [String]
    /// The ticked names, in the form names are compared in.
    private var tickedKeys: Set<String>

    /// Starts with the list's names that are already in the category
    /// ticked, and typed names new to the series ticked as extras.
    /// `seriesLists` holds every list of the series: a name that belongs
    /// to another of them (the list the category used before) is dropped,
    /// so it is not saved into this list.
    init(list: SeriesList, of seriesLists: [SeriesList], category: Int, in draft: PuzzleDraft) {
        self.list = list
        let slots = draft.categories.indices.contains(category) ? draft.categories[category].items : []
        limit = slots.count
        var seen = Set<String>()
        extras = slots.map(\.trimmed).filter { name in
            !name.isEmpty && list.index(ofItem: name) == nil
                && !seriesLists.contains { $0.index(ofItem: name) != nil }
                && seen.insert(name.nameKey).inserted
        }
        let chosen = draft.chosenItems(of: list, in: category)
        tickedKeys = Set((Array(chosen) + extras).map(\.nameKey))
    }

    /// How many names are ticked, extras included.
    var chosenCount: Int { tickedKeys.count }

    func isTicked(_ name: String) -> Bool { tickedKeys.contains(name.nameKey) }

    /// Whether tapping a name would change it: a ticked name can always be
    /// unticked, an unticked one only while there is a slot left.
    func canToggle(_ name: String) -> Bool { isTicked(name) || chosenCount < limit }

    /// Ticks or unticks a name. Does nothing when every slot is taken.
    mutating func toggle(_ name: String) {
        if isTicked(name) {
            tickedKeys.remove(name.nameKey)
        } else if chosenCount < limit {
            tickedKeys.insert(name.nameKey)
        }
    }

    // MARK: Choosing many at once

    /// How many of the list's names can be ticked: the item slots less
    /// those the ticked extras take.
    private var room: Int { max(limit - keptExtras.count, 0) }

    /// The names "choose all" ticks: all of the list when it fits in the
    /// room, otherwise as many as fit, from the top of the list.
    private var chooseAllNames: [String] { Array(list.items.prefix(room)) }

    /// What the "choose all" button says, which is what it does: "Choose
    /// All" only when every name of the list fits.
    var chooseAllLabel: String {
        if list.items.count <= room { return "Choose All" }
        return room == 1 ? "Choose the First Name" : "Choose First \(room)"
    }

    /// False when "choose all" would change nothing or there is no room.
    var canChooseAll: Bool { !chooseAllNames.isEmpty && chosenItems != chooseAllNames }

    /// Ticks every name of the list, or the first ones when the list has
    /// more than there is room for, and unticks the rest of the list.
    /// Ticked extras stay ticked.
    mutating func chooseAll() {
        let names = chooseAllNames
        guard !names.isEmpty else { return }
        clearList()
        tickedKeys.formUnion(names.map(\.nameKey))
    }

    /// False when none of the list's names is ticked.
    var canClearList: Bool { !chosenItems.isEmpty }

    /// Unticks every name of the list. Ticked extras stay ticked, so
    /// names the person typed are not lost.
    mutating func clearList() {
        tickedKeys.subtract(list.items.map(\.nameKey))
    }

    /// The line above the names, such as "Choose up to 4 · 3 chosen".
    var header: String { "Choose up to \(limit) · \(chosenCount) chosen" }

    /// The ticked names of the list, in the list's order.
    var chosenItems: [String] { list.items.filter(isTicked) }

    /// The ticked extras, in the order they were typed.
    var keptExtras: [String] { extras.filter(isTicked) }

    /// Fills the category from the list with the ticked names, then puts
    /// the ticked extras in the slots after them. Slots left over are blank.
    func apply(to form: inout SetupForm, category: Int) {
        let chosen = chosenItems
        form.fill(category: category, from: list, choosing: Set(chosen))
        for (offset, name) in keptExtras.enumerated() {
            form.setItemName(name, category: category, item: chosen.count + offset)
        }
    }
}
