// Items read from a page, compared with those a category has. Pure data and
// text rules, no storage or UI.

import Foundation

/// A name on the page that may be one the category has.
struct ItemConflict: Hashable, Identifiable, Sendable {
    enum Choice: String, Codable, Hashable, Sendable {
        case keep, change, addBoth
    }

    let name: String
    let existing: String
    /// An import has every name once.
    var id: String { name }
    /// What the person chose; nil until they choose. Nothing is chosen for them.
    var choice: Choice?

    /// Two names that differ only in capitals can't both be in a category.
    var choices: [Choice] { name.nameKey == existing.nameKey ? [.keep, .change] : [.keep, .change, .addBoth] }

    func text(for choice: Choice) -> String {
        switch choice {
        case .keep: "Keep \(existing)"
        case .change: "Change it to \(name)"
        case .addBoth: "Add \(name) as another item"
        }
    }
}

/// Why an import can't be added yet.
enum ImportChoiceProblem: LocalizedError, Hashable, Sendable {
    /// A name or value that differs from the category's has no choice yet.
    case notChosen

    var errorDescription: String? { "Choose what to do with each difference first." }
}

/// What importing a list of names into a category does.
struct ItemImport: Hashable, Sendable {
    /// Names unlike any the category has.
    let new: [String]
    /// How many the category has already, spelled the same.
    let knownCount: Int
    var conflicts: [ItemConflict]

    init(_ names: [String], into list: SeriesList) {
        var keys = Set<String>()
        let names = names.map(\.trimmed).filter { !$0.isEmpty && keys.insert($0.nameKey).inserted }
        var new: [String] = []
        var known = 0
        var conflicts: [ItemConflict] = []
        // An item that is on the page itself is not another one misspelled.
        let others = list.items.filter { !keys.contains($0.nameKey) }
        for name in names {
            if let index = list.index(ofItem: name) {
                if list.items[index] == name { known += 1 } else { conflicts.append(ItemConflict(name: name, existing: list.items[index])) }
            } else if let like = others.first(where: { Self.areAlike($0, name) }) {
                conflicts.append(ItemConflict(name: name, existing: like))
            } else {
                new.append(name)
            }
        }
        self.new = new
        knownCount = known
        self.conflicts = conflicts
    }

    /// Adds the new names and does what was chosen for each conflict. A changed item keeps
    /// its icon and what is filled in. Throws `ImportChoiceProblem.notChosen`, and changes
    /// nothing, while a conflict has no choice.
    func apply(to list: inout SeriesList) throws {
        guard conflicts.allSatisfy({ $0.choice != nil }) else { throw ImportChoiceProblem.notChosen }
        for conflict in conflicts where conflict.choice != .keep {
            if conflict.choice == .change, let index = list.index(ofItem: conflict.existing) {
                try list.changeItem(at: index, to: conflict.name)
            } else {
                list.addItems([conflict.name])
            }
        }
        list.addItems(new)
    }

    /// Whether two names are likely one name read or spelled differently: the same but for
    /// accents and punctuation, or a letter or two apart. Names with other numbers in them
    /// ("Room 1", "Room 2") are different.
    static func areAlike(_ first: String, _ second: String) -> Bool {
        let a = plain(first), b = plain(second)
        guard a.filter(\.isNumber) == b.filter(\.isNumber) else { return false }
        if a == b { return !a.isEmpty }
        let length = max(a.count, b.count)
        let allowed = length >= 8 ? 2 : length >= 4 ? 1 : 0
        return abs(a.count - b.count) <= allowed && distance(a, b) <= allowed
    }

    private static func plain(_ name: String) -> [Character] {
        name.folding(options: [.diacriticInsensitive, .caseInsensitive], locale: nil).filter { $0.isLetter || $0.isNumber }.map { $0 }
    }

    /// How many letters have to be added, dropped or changed to make one the other.
    private static func distance(_ a: [Character], _ b: [Character]) -> Int {
        var row = Array(0...b.count)
        for (i, letter) in a.enumerated() {
            var diagonal = row[0]
            row[0] = i + 1
            for (j, other) in b.enumerated() {
                let cost = letter == other ? diagonal : min(diagonal, row[j], row[j + 1]) + 1
                diagonal = row[j + 1]
                row[j + 1] = cost
            }
        }
        return row[b.count]
    }
}
