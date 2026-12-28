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
    /// What can be filled in for each item, in the person's order.
    private(set) var properties: [ItemProperty] = []
    /// Properties put away. Their values stay, for the puzzles made while they
    /// were in use and for bringing them back.
    private(set) var archivedProperties: [ArchivedProperty] = []
    /// What is filled in, by the item's `nameKey` and then the property's
    /// `key`. Nothing is stored for a value that is not given.
    private var values: [String: [String: String]] = [:]

    init(id: UUID = UUID(), name: String, items: [String] = []) {
        self.id = id
        self.name = name
        self.items = items
        giveMissingIcons()
    }

    /// A puzzle's category as a list: its items, and for each what `list` has under
    /// the name that `source` gives, with that item's changes over it.
    init(of category: PuzzleCategory, from list: SeriesList?,
         source: (Int, String) -> (name: String, edits: PuzzleItemEdits.Item?)) {
        id = list?.id ?? UUID()
        name = category.name
        items = category.items
        properties = list?.properties ?? []
        archivedProperties = list?.archivedProperties ?? []
        for (index, item) in category.items.enumerated() {
            let (own, edits) = source(index, item)
            icons[item.nameKey] = edits?.icon ?? list?.icons[own.nameKey]
            let filled = (list?.values[own.nameKey] ?? [:]).merging(edits?.values ?? [:]) { $1 }.filter { !$0.value.isEmpty }
            values[item.nameKey] = filled.isEmpty ? nil : filled
        }
        giveMissingIcons()
    }

    /// Reads a saved list. Items saved without an icon get the
    /// one they would start with; one saved before properties has none.
    init(from decoder: Decoder) throws {
        let saved = try decoder.container(keyedBy: CodingKeys.self)
        id = try saved.decode(UUID.self, forKey: .id)
        name = try saved.decode(String.self, forKey: .name)
        items = try saved.decode([String].self, forKey: .items)
        icons = try saved.decodeIfPresent([String: ItemIcon].self, forKey: .icons) ?? [:]
        properties = try saved.decodeIfPresent([ItemProperty].self, forKey: .properties) ?? []
        archivedProperties = try saved.decodeIfPresent([ArchivedProperty].self, forKey: .archivedProperties) ?? []
        values = try saved.decodeIfPresent([String: [String: String]].self, forKey: .values) ?? [:]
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
        let removed = RemovedItem(name: items[index], icon: icon(for: items[index]), index: index,
                                  values: values[items[index].nameKey] ?? [:])
        items.remove(at: index)
        icons[removed.name.nameKey] = nil
        values[removed.name.nameKey] = nil
        return removed
    }

    /// Removes every one of these names that the list has.
    mutating func removeItems(named names: [String]) {
        let keys = Set(names.map(\.nameKey))
        items.removeAll { keys.contains($0.nameKey) }
        for key in keys {
            icons[key] = nil
            values[key] = nil
        }
    }

    /// Puts a removed item back where it was, or at the end of a list now shorter than that.
    mutating func restore(_ item: RemovedItem) throws {
        let name = try checkedItemName(item.name, replacing: nil)
        items.insert(name, at: min(item.index, items.count))
        icons[name.nameKey] = item.icon
        for property in properties + archivedProperties.map(\.property) {
            values[name.nameKey, default: [:]][property.key] = item.values[property.key]
        }
    }

    /// Puts another name at a position, which keeps its icon and what is filled in. The caller
    /// has checked the name and the position.
    mutating func replaceItem(at index: Int, with name: String) {
        let icon = icon(for: items[index])
        let filled = values.removeValue(forKey: items[index].nameKey)
        icons[items[index].nameKey] = nil
        items[index] = name
        icons[name.nameKey] = icon
        values[name.nameKey] = filled
    }

    // MARK: Properties

    /// What is filled in for an item, or nil when nothing is.
    func value(of property: ItemProperty.ID, for item: String) -> String? {
        values[item.nameKey]?[property.uuidString]
    }

    /// Fills in a value, or takes it out when there is nothing but spaces.
    /// Line breaks become spaces.
    mutating func setValue(_ value: String, of property: ItemProperty.ID, for item: String) throws {
        guard index(ofItem: item) != nil, properties.contains(where: { $0.id == property }) else {
            throw SeriesProblem.notFound
        }
        let line = value.split(whereSeparator: \.isNewline).joined(separator: " ").trimmed
        values[item.nameKey, default: [:]][property.uuidString] = line.isEmpty ? nil : line
    }

    /// Adds a property at the end, with nothing filled in, or brings back the archived one with that name.
    @discardableResult
    mutating func addProperty(_ name: String) throws -> ItemProperty {
        if let archived = archivedProperties.first(where: { $0.property.name.nameKey == name.nameKey }) {
            return try bringBackProperty(archived.id)
        }
        let property = ItemProperty(name: try checkedPropertyName(name, replacing: nil))
        properties.append(property)
        return property
    }

    /// Adds several at the end and returns those added. Empty names and
    /// names the category has, or that come twice, are left out.
    @discardableResult
    mutating func addProperties(_ names: [String]) -> [ItemProperty] {
        names.compactMap { try? addProperty($0) }
    }

    /// Renames a property, which keeps its values.
    mutating func renameProperty(_ id: ItemProperty.ID, to name: String) throws {
        let index = try propertyIndex(id)
        properties[index].name = try checkedPropertyName(name, replacing: index)
    }

    /// Moves a property to another place in the order.
    mutating func moveProperty(from index: Int, to place: Int) throws {
        guard properties.indices.contains(index), properties.indices.contains(place) else { throw SeriesProblem.notFound }
        properties.insert(properties.remove(at: index), at: place)
    }

    /// Puts a property away with its values.
    mutating func archiveProperty(_ id: ItemProperty.ID, on date: Date = Date()) throws {
        let index = try propertyIndex(id)
        archivedProperties.append(ArchivedProperty(property: properties.remove(at: index), index: index, date: date))
    }

    /// Puts an archived property back where it was, with its values.
    @discardableResult
    mutating func bringBackProperty(_ id: ItemProperty.ID) throws -> ItemProperty {
        guard let place = archivedProperties.firstIndex(where: { $0.id == id }) else { throw SeriesProblem.notFound }
        let archived = archivedProperties[place]
        _ = try checkedPropertyName(archived.property.name, replacing: nil)
        archivedProperties.remove(at: place)
        properties.insert(archived.property, at: min(archived.index, properties.count))
        return archived.property
    }

    /// Removes a property for good, archived or not, with its values.
    mutating func removeProperty(_ id: ItemProperty.ID) throws {
        guard (properties + archivedProperties.map(\.property)).contains(where: { $0.id == id }) else { throw SeriesProblem.notFound }
        properties.removeAll { $0.id == id }
        archivedProperties.removeAll { $0.id == id }
        for item in values.keys { values[item]?[id.uuidString] = nil }
    }

    /// The archived properties that a puzzle made on a date had, and that are filled in for an item.
    func archivedProperties(for item: String, inPuzzleFrom date: Date) -> [ItemProperty] {
        archivedProperties.filter { $0.date > date && value(of: $0.id, for: item) != nil }.map(\.property)
    }

    /// Takes another list's properties, and the values of the items both have.
    mutating func copyProperties(from other: SeriesList) {
        properties = other.properties
        archivedProperties = other.archivedProperties
        values = other.values.filter { index(ofItem: $0.key) != nil }
    }

    /// Whether another list has the same properties in the same order, and the
    /// same filled in for every item of this one.
    func hasSameProperties(as other: SeriesList) -> Bool {
        properties == other.properties && archivedProperties == other.archivedProperties && items.allSatisfy { item in
            (properties + archivedProperties.map(\.property)).allSatisfy { value(of: $0.id, for: item) == other.value(of: $0.id, for: item) }
        }
    }

    /// What stops a property having this name, or nil when it can.
    func problemWithProperty(named name: String, replacing id: ItemProperty.ID? = nil) -> SeriesProblem? {
        do {
            _ = try checkedPropertyName(name, replacing: properties.firstIndex { $0.id == id })
            return nil
        } catch {
            return error
        }
    }

    private func propertyIndex(_ id: ItemProperty.ID) throws -> Int {
        guard let index = properties.firstIndex(where: { $0.id == id }) else { throw SeriesProblem.notFound }
        return index
    }

    private func checkedPropertyName(_ name: String, replacing own: Int?) throws(SeriesProblem) -> String {
        guard !name.trimmed.isEmpty else { throw .missingPropertyName }
        let taken = properties.enumerated().contains { $0.offset != own && $0.element.name.nameKey == name.nameKey }
        if taken { throw .duplicatePropertyName }
        return name.trimmed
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
    /// What was filled in, by the property's `key`.
    var values: [String: String] = [:]
}
