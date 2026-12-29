// Making one property of two that mean the same, such as "Eyes" and "Eye color" from two photos.

import Foundation

/// Two properties of a category to be made one, and what is chosen where they differ.
struct PropertyCombination: Hashable, Sendable {
    enum Choice: Hashable, CaseIterable, Sendable {
        case first, second, both
    }

    /// An item for which both are filled in, and not with the same.
    struct Conflict: Hashable, Identifiable, Sendable {
        let item: String
        let first: String
        let second: String
        /// Nil until the person has chosen.
        var choice: Choice?

        var id: String { item }

        func value(for choice: Choice) -> String {
            switch choice {
            case .first: first
            case .second: second
            case .both: "\(first), \(second)"
            }
        }
    }

    /// In the category's order.
    let first: ItemProperty
    let second: ItemProperty
    /// The one that stays, with its name. The other is archived.
    var kept: ItemProperty.ID
    var conflicts: [Conflict]

    /// Nil when the category doesn't have both.
    init?(_ ids: Set<ItemProperty.ID>, in list: SeriesList) {
        let both = list.properties.filter { ids.contains($0.id) }
        guard both.count == 2 else { return nil }
        let (first, second) = (both[0], both[1])
        (self.first, self.second, kept) = (first, second, both[0].id)
        conflicts = list.items.compactMap { item in
            guard let one = list.value(of: first.id, for: item), let other = list.value(of: second.id, for: item),
                  one.nameKey != other.nameKey else { return nil }
            return Conflict(item: item, first: one, second: other)
        }
    }

    var archived: ItemProperty { kept == first.id ? second : first }
    var openCount: Int { conflicts.count { $0.choice == nil } }

    mutating func chooseForAll(_ choice: Choice) {
        for index in conflicts.indices { conflicts[index].choice = choice }
    }
}

extension SeriesList {
    /// Fills in the property that stays with what either has, and archives the other as it was.
    /// Changes nothing while a choice is missing.
    mutating func combine(_ combination: PropertyCombination, on date: Date = Date()) throws {
        guard combination.openCount == 0 else { throw ImportChoiceProblem.notChosen }
        var list = self
        let chosen = Dictionary(combination.conflicts.map { ($0.item, $0) }) { first, _ in first }
        for item in items {
            let value = if let conflict = chosen[item], let choice = conflict.choice {
                conflict.value(for: choice)
            } else {
                value(of: combination.kept, for: item) ?? value(of: combination.archived.id, for: item)
            }
            try list.setValue(value ?? "", of: combination.kept, for: item)
        }
        try list.archiveProperty(combination.archived.id, on: date)
        self = list
    }
}
