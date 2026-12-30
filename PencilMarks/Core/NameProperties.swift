// What the page about a name in a puzzle can show of the name's properties,
// which are kept in the puzzle's series.

import Foundation

/// The properties of a name in a puzzle, or why there are none to show.
enum NameProperties: Hashable, Sendable {
    case noSeries
    case unreadable
    case noCategory(name: String, series: String)
    case noItem(name: String, category: String, series: String)
    /// The category has no properties yet.
    case empty(category: String)
    case shown

    /// `series` is nil for a puzzle in none, or whose series was deleted.
    /// `date` is when the puzzle was made.
    init(item: String, category: String, series: PuzzleSeries?, puzzleFrom date: Date = Date()) {
        guard let series else {
            self = .noSeries
            return
        }
        guard let list = series.list(named: category) else {
            self = .noCategory(name: category, series: series.name)
            return
        }
        if list.index(ofItem: item) == nil {
            self = .noItem(name: item, category: list.name, series: series.name)
        } else {
            self = list.properties.isEmpty && list.archivedProperties(for: item, inPuzzleFrom: date).isEmpty ? .empty(category: list.name) : .shown
        }
    }

    /// The sentence shown in place of the properties; nil when there are some.
    var text: String? {
        switch self {
        case .noSeries: "This puzzle is not in a series, so its names have no properties."
        case .unreadable: "The properties couldn't be read."
        case let .noCategory(name, series): "The series \(series) has no category called \(name)."
        case let .noItem(name, category, series): "\(name) is not in \(category) in the series \(series)."
        case let .empty(category): "\(category) has no properties yet."
        case .shown: nil
        }
    }
}

/// Going through several items to fill in their properties, one at a time.
struct FillWalk: Hashable, Sendable {
    let items: [String]
    private(set) var index: Int

    /// Starts at one of the items, or at the first with nothing filled in,
    /// or at the first of all.
    init(_ items: [String], in list: SeriesList?, startingAt start: String? = nil) {
        self.items = items
        index = items.firstIndex { item in
            start.map { $0 == item } ?? (list?.filledCount(for: item) == 0)
        } ?? 0
    }

    var item: String { items.indices.contains(index) ? items[index] : "" }
    var next: String? { items.indices.contains(index + 1) ? items[index + 1] : nil }

    /// "2 of 8. Next: Ben", or nil with only one item.
    var text: String? {
        guard items.count > 1 else { return nil }
        return "\(index + 1) of \(items.count). " + (next.map { "Next: \($0)" } ?? "This is the last.")
    }

    mutating func advance() { if next != nil { index += 1 } }
}
