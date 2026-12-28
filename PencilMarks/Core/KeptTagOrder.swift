// The order tags are shown in while a page or sheet is open.

import Foundation

/// Keeps tags where they were first shown, so none moves under the finger.
/// New ones come last, and one that was deleted has its place back after Undo.
struct KeptTagOrder: Hashable, Sendable {
    private(set) var ids: [UUID] = []

    /// Puts tags it doesn't know yet at the end.
    mutating func follow(_ tags: [LibraryTag]) {
        let known = Set(ids)
        ids += tags.map(\.id).filter { !known.contains($0) }
    }

    /// Tags, or what is known about them, in this order; those it doesn't know last.
    func sorted<Item: Identifiable>(_ items: [Item]) -> [Item] where Item.ID == UUID {
        let places = Dictionary(uniqueKeysWithValues: ids.enumerated().map { ($1, $0) })
        return items.enumerated().sorted {
            (places[$0.element.id] ?? ids.count, $0.offset) < (places[$1.element.id] ?? ids.count, $1.offset)
        }.map(\.element)
    }
}
