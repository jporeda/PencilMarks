// The order tags are shown in while a page or sheet is open.

import Foundation

/// Keeps tags where they were first shown, so none moves under the finger.
/// New ones come last, and one that was deleted has its place back after Undo.
struct KeptTagOrder: Hashable, Sendable {
    private(set) var ids: [UUID] = []

    init() {}

    /// Puts tags it doesn't know yet at the end.
    mutating func follow(_ tags: [LibraryTag]) {
        let known = Set(ids)
        ids += tags.map(\.id).filter { !known.contains($0) }
    }

    /// Forgets the tags that are gone, for when nothing can be undone any more.
    mutating func drop(exceptIn tags: [LibraryTag]) {
        let there = Set(tags.map(\.id))
        ids.removeAll { !there.contains($0) }
    }

    /// Tags, or what is known about them, in this order; those it doesn't know last.
    func sorted<Item: Identifiable>(_ items: [Item]) -> [Item] where Item.ID == UUID {
        let places = Dictionary(uniqueKeysWithValues: ids.enumerated().map { ($1, $0) })
        return items.enumerated().sorted {
            (places[$0.element.id] ?? ids.count, $0.offset) < (places[$1.element.id] ?? ids.count, $1.offset)
        }.map(\.element)
    }
}

/// As one text, the only form the app's settings keep it in.
extension KeptTagOrder: RawRepresentable {
    init?(rawValue: String) { ids = rawValue.split(separator: ",").compactMap { UUID(uuidString: String($0)) } }

    var rawValue: String { ids.map(\.uuidString).joined(separator: ",") }
}
