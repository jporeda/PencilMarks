// One list of a series: a name, and the names in it with their icons.
// Pure data, no storage or UI.

import Foundation

/// One list of a series (for example "People") and the names in it. The
/// person sees it called a category. A list may hold any number of names.
/// Its editing methods refuse empty and duplicate names.
struct SeriesList: Codable, Hashable, Identifiable, Sendable {
    var id: UUID
    var name: String
    private(set) var items: [String]
    /// Icons by the item's `nameKey`, one for every item; read them with `icon(for:)`.
    private(set) var icons: [String: ItemIcon] = [:]

    init(id: UUID = UUID(), name: String, items: [String] = []) {
        self.id = id
        self.name = name
        self.items = items
        giveMissingIcons()
    }

    /// Reads a saved list. Items saved without an icon get the one they would start with.
    init(from decoder: Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        id = try values.decode(UUID.self, forKey: .id)
        name = try values.decode(String.self, forKey: .name)
        items = try values.decode([String].self, forKey: .items)
        icons = try values.decodeIfPresent([String: ItemIcon].self, forKey: .icons) ?? [:]
        giveMissingIcons()
    }

    /// How many items it has in words, such as "3 items".
    var itemCountText: String { items.count == 1 ? "1 item" : "\(items.count) items" }

    /// Where a name is in the list, ignoring case and surrounding spaces.
    func index(ofItem name: String) -> Int? {
        let key = name.nameKey
        return items.firstIndex { $0.nameKey == key }
    }

    /// An item's icon.
    func icon(for item: String) -> ItemIcon {
        icons[item.nameKey] ?? .suggested(for: item)
    }

    /// The icon a new name would start with here.
    func suggestedIcon(for name: String) -> ItemIcon { letterColors.icon(for: name) }

    /// Adds a name at the end, with the icon it would start with unless given one.
    mutating func addItem(_ name: String, icon: ItemIcon? = nil) throws {
        let name = try checkedItemName(name, replacing: nil)
        icons[name.nameKey] = icon ?? suggestedIcon(for: name)
        items.append(name)
    }

    /// Adds several names at the end and returns those added. Empty names
    /// and names the list has, or that come twice, are left out.
    @discardableResult
    mutating func addItems(_ names: [String]) -> [String] {
        var keys = Set(items.map(\.nameKey))
        var colors = letterColors
        var added: [String] = []
        for name in names.map(\.trimmed) where !name.isEmpty && keys.insert(name.nameKey).inserted {
            let icon = colors.icon(for: name)
            colors.note(name, icon)
            icons[name.nameKey] = icon
            added.append(name)
        }
        items += added
        return added
    }

    /// Changes the name at a position, and its icon when given one.
    /// Changing only the capitals is allowed.
    mutating func changeItem(at index: Int, to name: String, icon: ItemIcon? = nil) throws {
        guard items.indices.contains(index) else { throw SeriesProblem.notFound }
        let name = try checkedItemName(name, replacing: index)
        replaceItem(at: index, with: name)
        if let icon { icons[name.nameKey] = icon }
    }

    /// Removes the name at a position, and its icon. What it returns puts them back.
    @discardableResult
    mutating func removeItem(at index: Int) throws -> RemovedItem {
        guard items.indices.contains(index) else { throw SeriesProblem.notFound }
        let removed = RemovedItem(name: items[index], icon: icon(for: items[index]), index: index)
        items.remove(at: index)
        icons[removed.name.nameKey] = nil
        return removed
    }

    /// Removes every one of these names that the list has.
    mutating func removeItems(named names: [String]) {
        let keys = Set(names.map(\.nameKey))
        items.removeAll { keys.contains($0.nameKey) }
        for key in keys { icons[key] = nil }
    }

    /// Puts a removed item back where it was, or at the end of a list now shorter than that.
    mutating func restore(_ item: RemovedItem) throws {
        let name = try checkedItemName(item.name, replacing: nil)
        items.insert(name, at: min(item.index, items.count))
        icons[name.nameKey] = item.icon
    }

    /// Puts another name at a position, which keeps its icon. The caller
    /// has checked the name and the position.
    mutating func replaceItem(at index: Int, with name: String) {
        let icon = icon(for: items[index])
        icons[items[index].nameKey] = nil
        items[index] = name
        icons[name.nameKey] = icon
    }

    /// A name trimmed, refused when empty or when a position other than
    /// `own` already has it.
    private func checkedItemName(_ name: String, replacing own: Int?) throws -> String {
        guard !name.trimmed.isEmpty else { throw SeriesProblem.missingItemName }
        if let found = index(ofItem: name), found != own { throw SeriesProblem.duplicateItemName }
        return name.trimmed
    }

    private var letterColors: LetterColors {
        var colors = LetterColors()
        for item in items {
            if let icon = icons[item.nameKey] { colors.note(item, icon) }
        }
        return colors
    }

    private mutating func giveMissingIcons() {
        guard items.contains(where: { icons[$0.nameKey] == nil }) else { return }
        var colors = letterColors
        for item in items where icons[item.nameKey] == nil {
            let icon = colors.icon(for: item)
            colors.note(item, icon)
            icons[item.nameKey] = icon
        }
    }
}

/// An item taken out of a list, with what is needed to put it back.
struct RemovedItem: Hashable, Sendable {
    let name: String
    let icon: ItemIcon
    let index: Int
}
