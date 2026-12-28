// What a clue is about: the names it mentions and the sections of the grid
// where it can be marked. Also which clue to point the person back to.

import Foundation

/// One place in the grid a clue is about.
struct CluePlace: Hashable, Identifiable, Sendable {
    var section: GridBlock
    /// The square that pairs two names of the clue; nil for a clue that
    /// compares, which is about an item's whole row or column there.
    var square: CellAddress?
    /// For example "Dot and Library".
    var title: String

    var id: String { "\(section.rowCategory)-\(section.columnCategory)-\(title)" }
}

/// The names in a clue and the places it is about.
struct ClueSubject: Hashable, Sendable {
    let items: [ItemRef]
    let places: [CluePlace]

    /// The sections of the places, each once, in the order the clue gives them.
    var sections: [GridBlock] {
        places.map(\.section).reduce(into: []) { found, section in if !found.contains(section) { found.append(section) } }
    }

    /// From the clue as the app made it, or else from the names in its words.
    init(text: String, made: GridClue?, definition: GridDefinition) {
        let shape = GridShape(categoryCount: definition.categories.count, itemCount: definition.itemCount)
        if let made, made.isValid(in: shape) {
            items = made.items
            places = Self.places(for: made, definition)
        } else {
            items = NameFinder.items(in: text, of: definition)
            places = Self.pairs(of: items, definition)
        }
    }

    private static func places(for clue: GridClue, _ definition: GridDefinition) -> [CluePlace] {
        switch clue {
        case .same, .different, .allDifferent:
            return pairs(of: clue.items, definition)
        case let .either(subject, first, second):
            return [first, second].compactMap { place(subject, $0, definition) }
        case let .before(first, second, category), let .adjacent(first, second, category):
            return compared(first, second, category, definition)
        case let .exactly(first, second, _, category):
            return compared(first, second, category, definition)
        }
    }

    /// Every two names from different categories.
    private static func pairs(of items: [ItemRef], _ definition: GridDefinition) -> [CluePlace] {
        items.indices.flatMap { index in
            items[(index + 1)...].compactMap { place(items[index], $0, definition) }
        }
    }

    private static func place(_ first: ItemRef, _ second: ItemRef, _ definition: GridDefinition) -> CluePlace? {
        guard first.category != second.category else { return nil }
        let square = CellAddress(first, second)
        return definition.section(of: square).map {
            CluePlace(section: $0, square: square, title: definition.pairName(square))
        }
    }

    /// Each item against the ordered category first, since that is what
    /// the clue compares, then the two against each other.
    private static func compared(_ first: ItemRef, _ second: ItemRef, _ ordered: Int,
                                 _ definition: GridDefinition) -> [CluePlace] {
        let together = place(first, second, definition)
        let along = [first, second].filter { $0.category != ordered }.compactMap { item -> CluePlace? in
            let anySquare = CellAddress(item, ItemRef(category: ordered, item: 0))
            guard let section = definition.section(of: anySquare), section != together?.section else { return nil }
            return CluePlace(section: section, square: nil,
                             title: "\(definition.name(of: item)) and \(definition.categories[ordered].name)")
        }
        return along + [together].compactMap { $0 }
    }
}

/// The button that takes the person to a clue they left.
struct ClueShortcut: Hashable, Sendable {
    var clueID: Clue.ID
    /// "Go to Clue 4", or "Partly Done: 3 Clues".
    var title: String

    /// The first skipped clue: not done, and before one the person has got
    /// to. When there is none, the first partly done clue. The clue being
    /// read is never pointed at, and a statement, which is never done, isn't either.
    static func next(in clues: [Clue], reading id: Clue.ID?) -> ClueShortcut? {
        let reached = clues.lastIndex { $0.id == id || $0.state != .notDone } ?? 0
        if let index = clues.prefix(reached).firstIndex(where: { $0.kind == .clue && $0.state == .notDone && $0.id != id }) {
            return ClueShortcut(clueID: clues[index].id, title: "Go to Clue \(index + 1)")
        }
        let partly = clues.filter { $0.state == .partlyDone && $0.id != id }
        guard let first = partly.first else { return nil }
        return ClueShortcut(clueID: first.id,
                            title: "Partly Done: \(OrganizeWording.count(partly.count, "Clue"))")
    }
}
