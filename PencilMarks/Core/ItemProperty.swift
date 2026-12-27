// The properties of a category (such as "Eye color" for People), and the
// words the screens use for them. Pure data, no storage or UI.

import Foundation

/// One thing that can be filled in for each item of a category. Its values
/// are plain text and are kept in the `SeriesList`.
struct ItemProperty: Codable, Hashable, Identifiable, Sendable {
    var id = UUID()
    var name: String

    /// What the values are stored under.
    var key: String { id.uuidString }

    /// Whether what is typed is most likely a number, so the keyboard shows them.
    var usesNumbers: Bool {
        let first = name.nameKey.split(whereSeparator: { !$0.isLetter }).first ?? ""
        return ["age", "height", "weight", "year"].contains(first)
    }

    /// Shown for a value that is not given. The app never fills one in.
    static let notFilledIn = "Not filled in"
}

/// A property taken out of a list, with what is needed to put it back.
struct RemovedProperty: Hashable, Sendable {
    let property: ItemProperty
    let index: Int
    /// What was filled in, by the item's `nameKey`.
    let values: [String: String]
}

extension SeriesList {
    /// "2 of 3 filled in" for one item, or nil in a category without properties.
    func filledText(for item: String) -> String? {
        properties.isEmpty ? nil : "\(filledCount(for: item)) of \(properties.count) filled in"
    }

    /// How many of the properties are filled in for an item.
    func filledCount(for item: String) -> Int {
        properties.count { value(of: $0.id, for: item) != nil }
    }

    /// "3 of 8": how many items have this property filled in. Nil without items.
    func filledText(of property: ItemProperty.ID) -> String? {
        items.isEmpty ? nil : "\(items.count { value(of: property, for: $0) != nil }) of \(items.count)"
    }
}

/// Names of properties offered for well-known categories, and values
/// offered for well-known properties. Only offered, never filled in.
enum PropertySuggestions {
    /// The suggested names a category doesn't have yet.
    static func names(for list: SeriesList) -> [String] {
        let have = Set(list.properties.map(\.name.nameKey))
        return names(forCategory: list.name).filter { !have.contains($0.nameKey) }
    }

    static func names(forCategory category: String) -> [String] {
        let key = category.nameKey
        return byCategory.first { $0.categories.contains(key) }?.names ?? []
    }

    /// The row that opens a category's properties when it has none.
    static func invitation(forCategory category: String) -> String {
        names(forCategory: category) == people ? "Add age, eye color and more" : "Add properties"
    }

    /// Values to choose from before any item has one.
    static func values(for property: ItemProperty) -> [String] {
        switch property.name.nameKey {
        case "left- or right-handed", "handedness", "handed": ["Left", "Right"]
        case "eye color", "eye colour", "eyes": ["Brown", "Blue", "Green", "Hazel", "Gray"]
        case "hair color", "hair colour", "hair": ["Black", "Brown", "Blond", "Red", "Gray"]
        case "indoors or outdoors": ["Indoors", "Outdoors"]
        default: []
        }
    }

    private static let people = ["Age", "Eye color", "Hair color", "Height", "Weight", "Left- or right-handed"]

    private static let byCategory: [(categories: Set<String>, names: [String])] = [
        (["people", "person", "persons", "characters", "character", "suspects", "suspect", "guests", "guest",
          "friends", "friend", "family", "players", "player", "cast", "students", "student", "children", "kids",
          "neighbors", "neighbours"], people),
        (["pets", "pet", "animals", "animal", "dogs", "cats"], ["Kind", "Age", "Color", "Size"]),
        (["places", "place", "rooms", "room", "locations", "location"], ["Kind", "Size", "Indoors or outdoors"]),
        (["things", "thing", "items", "objects", "gifts", "weapons"], ["Color", "Size", "Weight", "Made of"])
    ]
}
