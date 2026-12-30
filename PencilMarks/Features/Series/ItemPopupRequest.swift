// What the box for one item of a category starts with, and its rules for saving.

import Foundation

/// Changing an item a category has.
struct ItemPopupRequest: Identifiable, Hashable {
    let id = UUID()
    /// Where the item is in the category.
    let index: Int
    let name: String
    let icon: ItemIcon
    /// The category as it was when the box opened.
    let list: SeriesList
    var categoryName: String { list.name }
    /// Opens on the icons instead of with the cursor in the name.
    let startsOnIcon: Bool

    init(_ index: Int, in list: SeriesList, startsOnIcon: Bool = false) {
        self.index = index
        name = list.items[index]
        icon = list.icon(for: name)
        self.list = list
        self.startsOnIcon = startsOnIcon
    }
}

/// What is typed and chosen in the box.
struct ItemEntry: Equatable {
    var text: String
    var icon: ItemIcon
    /// Values typed or chosen here, by property. Those not touched are not in it.
    var values: [ItemProperty.ID: String] = [:]
    private(set) var problem: String?
    /// True once the box should close. A second report of one press of
    /// Return then does nothing.
    private(set) var isFinished = false

    init(_ request: ItemPopupRequest) {
        text = request.name
        icon = request.icon
    }

    /// Whether there is anything to save.
    func hasChanges(from request: ItemPopupRequest) -> Bool {
        text.trimmed != request.name || icon != request.icon
            || values.contains { $0.value.trimmed != request.list.value(of: $0.key, for: request.name) ?? "" }
    }

    /// Saves the item. `save` answers with what is wrong, or nil.
    mutating func submit(_ save: (String, ItemIcon, [ItemProperty.ID: String]) -> String?) {
        guard !isFinished else { return }
        problem = save(text, icon, values)
        isFinished = problem == nil
    }
}
