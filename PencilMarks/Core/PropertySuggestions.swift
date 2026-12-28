// Names of properties offered for well-known categories, and which of them
// the person has removed. Pure data, no storage or UI.

import Foundation

/// The names offered. Only names are offered, never values.
enum PropertySuggestions {
    /// The suggested names a category doesn't have yet and the person hasn't removed.
    static func names(for list: SeriesList, removed: RemovedSuggestions) -> [String] {
        let have = Set((list.properties + list.archivedProperties.map(\.property)).map(\.name.nameKey))
        return names(forCategory: list.name, removed: removed).filter { !have.contains($0.nameKey) }
    }

    static func names(forCategory category: String, removed: RemovedSuggestions = .init()) -> [String] {
        guard let kind = kind(of: category) else { return [] }
        return kind.names.filter { !removed.contains($0, of: kind.title) }
    }

    /// The row that opens a category's properties when it has none.
    static func invitation(forCategory category: String, removed: RemovedSuggestions) -> String {
        names(forCategory: category, removed: removed) == people ? "Add age, eye color and more" : "Add properties"
    }

    /// Whether two category names are names for the same kind of thing, as Location and Places are.
    static func areSameKind(_ first: String, _ second: String) -> Bool {
        kind(of: first).map { $0.title == kind(of: second)?.title } ?? false
    }

    /// Whether a category's name says that its items are people.
    static func isPeople(_ category: String) -> Bool {
        kind(of: category)?.title == "people" || ["who", "name", "names"].contains(category.nameKey)
    }

    /// A kind of category, by any of the names people give it.
    fileprivate struct Kind {
        /// What removed suggestions are kept under.
        let title: String
        let categories: Set<String>
        let names: [String]
    }

    fileprivate static func kind(of category: String) -> Kind? {
        let key = category.nameKey
        return kinds.first { $0.categories.contains(key) }
    }

    private static let people = ["Age", "Eye color", "Hair color", "Height", "Weight", "Left- or right-handed"]

    private static let kinds = [
        Kind(title: "people", categories: [
            "people", "person", "persons", "characters", "character", "suspects", "suspect", "guests", "guest",
            "friends", "friend", "family", "players", "player", "cast", "students", "student", "children", "kids",
            "neighbors", "neighbours"], names: people),
        Kind(title: "pets", categories: ["pets", "pet", "animals", "animal", "dogs", "cats"],
             names: ["Kind", "Age", "Color", "Size"]),
        Kind(title: "places", categories: ["places", "place", "rooms", "room", "locations", "location"],
             names: ["Kind", "Size", "Indoors or outdoors"]),
        Kind(title: "things", categories: ["things", "thing", "items", "objects", "gifts", "weapons"],
             names: ["Color", "Size", "Weight", "Made of"])
    ]
}

/// The suggestions the person doesn't want to see. One removed for People is
/// gone for every category like it, in every series, but not for Pets. The
/// raw value is what is saved.
struct RemovedSuggestions: RawRepresentable, Equatable, Sendable {
    static let storageKey = "removedPropertySuggestions"

    private var keys: Set<String> = []

    init() {}

    init?(rawValue: String) {
        keys = Set(rawValue.split(separator: "\n").map(String.init))
    }

    var rawValue: String { keys.sorted().joined(separator: "\n") }

    mutating func remove(_ names: [String], forCategory category: String) {
        guard let kind = PropertySuggestions.kind(of: category) else { return }
        for name in names { keys.insert(Self.key(name, of: kind.title)) }
    }

    /// Offers everything removed for a category like this one again.
    mutating func bringBack(forCategory category: String) {
        guard let kind = PropertySuggestions.kind(of: category) else { return }
        keys.subtract(kind.names.map { Self.key($0, of: kind.title) })
    }

    /// Whether anything was removed for a category like this one.
    func hasAny(forCategory category: String) -> Bool {
        guard let kind = PropertySuggestions.kind(of: category) else { return false }
        return kind.names.contains { contains($0, of: kind.title) }
    }

    fileprivate func contains(_ name: String, of kind: String) -> Bool { keys.contains(Self.key(name, of: kind)) }

    private static func key(_ name: String, of kind: String) -> String { "\(kind)/\(name.nameKey)" }
}
