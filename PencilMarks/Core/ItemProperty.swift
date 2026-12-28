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

/// A property put away. The category keeps what was filled in.
struct ArchivedProperty: Codable, Hashable, Identifiable, Sendable {
    let property: ItemProperty
    /// Where it was in the order.
    let index: Int
    /// When it was archived. Puzzles made before this still show it.
    let date: Date

    var id: ItemProperty.ID { property.id }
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
