// Which values of a property are offered as buttons, so a value used before
// takes one tap. Pure rules, no UI.

import Foundation

/// The buttons for one property while a page is open. Their order is set
/// when the page opens, so a button never moves under a finger.
struct ValueChoices: Hashable, Sendable {
    static let most = 6

    /// The buttons every item's row has.
    private(set) var shared: [String]
    /// Every value in use, most used first, and then the built-in ones.
    private var all: [String]
    /// What each item has had since the page opened, by its `nameKey`, so
    /// a wrong tap is taken back with one tap.
    private var had: [String: [String]] = [:]

    init(property: ItemProperty, in list: SeriesList) {
        var uses: [(key: String, spellings: [(text: String, count: Int)])] = []
        for item in list.items {
            guard let value = list.value(of: property.id, for: item) else { continue }
            had[item.nameKey] = [value]
            let place = uses.firstIndex { $0.key == value.nameKey } ?? {
                uses.append((value.nameKey, []))
                return uses.count - 1
            }()
            if let same = uses[place].spellings.firstIndex(where: { $0.text == value }) {
                uses[place].spellings[same].count += 1
            } else {
                uses[place].spellings.append((value, 1))
            }
        }
        // By place too, since a sort may not keep equal ones in order.
        let ranked = uses.enumerated().sorted { first, second in
            let counts = [first, second].map { $0.element.spellings.reduce(0) { $0 + $1.count } }
            return counts[0] == counts[1] ? first.offset < second.offset : counts[0] > counts[1]
        }
        all = ranked.map { use in
            use.element.spellings.dropFirst().reduce(use.element.spellings[0]) { $1.count > $0.count ? $1 : $0 }.text
        }
        for value in PropertySuggestions.values(for: property) { Self.add(value, to: &all) }
        shared = Array(all.prefix(Self.most))
    }

    /// The buttons of an item's row. While the person types, those that
    /// start with what is typed.
    func buttons(for item: String, typing typed: String? = nil) -> [String] {
        if let typed, !typed.trimmed.isEmpty {
            return Array(all.filter { $0.nameKey.hasPrefix(typed.nameKey) }.prefix(Self.most))
        }
        var buttons = shared
        for value in had[item.nameKey] ?? [] { Self.add(value, to: &buttons) }
        return buttons
    }

    /// Notes a value an item was given, once it is typed or tapped.
    mutating func note(_ value: String, for item: String) {
        let value = value.trimmed
        guard !value.isEmpty else { return }
        Self.add(value, to: &had[item.nameKey, default: []])
        Self.add(value, to: &all)
        if shared.count < Self.most { Self.add(value, to: &shared) }
    }

    private static func add(_ value: String, to values: inout [String]) {
        if !values.contains(where: { $0.nameKey == value.nameKey }) { values.append(value) }
    }
}
