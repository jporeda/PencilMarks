// What the list of series shows, as plain values, so it can be tested and
// rows never hold a series that has been deleted.

import Foundation

/// What one row in the list of series shows.
struct SeriesEntry: Identifiable, Hashable {
    var id: UUID
    var name: String
    /// How many saved puzzles are in the series.
    var puzzleCount: Int

    /// The count in words, such as "3 puzzles".
    var puzzleCountText: String {
        switch puzzleCount {
        case 0: "No puzzles"
        case 1: "1 puzzle"
        default: "\(puzzleCount) puzzles"
        }
    }
}

/// Builds the rows for the list of series.
enum SeriesEntries {
    /// One entry per series, by name, each with the number of puzzles
    /// whose series it is. `puzzleSeriesIDs` holds every saved puzzle's
    /// series, nil for a puzzle in none.
    static func make(series: [(id: UUID, name: String)], puzzleSeriesIDs: [UUID?]) -> [SeriesEntry] {
        var counts: [UUID: Int] = [:]
        for id in puzzleSeriesIDs.compactMap({ $0 }) {
            counts[id, default: 0] += 1
        }
        return series
            .map { SeriesEntry(id: $0.id, name: $0.name, puzzleCount: counts[$0.id] ?? 0) }
            .sorted {
                // Ties are broken by id so the order never shuffles.
                let order = $0.name.localizedCaseInsensitiveCompare($1.name)
                if order != .orderedSame { return order == .orderedAscending }
                return $0.id.uuidString < $1.id.uuidString
            }
    }
}
