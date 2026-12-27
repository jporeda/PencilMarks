// What the list of series shows, as plain values, so it can be tested and
// rows never hold a series that has been deleted.

import Foundation

/// What one row in the list of series shows.
struct SeriesEntry: Identifiable, Hashable {
    var id: UUID
    var name: String
    var inProgressCount: Int
    var finishedCount: Int

    /// The counts in words, such as "2 in progress, 1 finished".
    var countText: String {
        let parts = [(inProgressCount, "in progress"), (finishedCount, "finished")]
            .filter { $0.0 > 0 }
            .map { "\($0.0) \($0.1)" }
        return parts.isEmpty ? "No puzzles yet" : parts.joined(separator: ", ")
    }
}

/// Builds the rows for the list of series.
enum SeriesEntries {
    /// One entry per series, by name, counting the puzzles whose series it
    /// is. `puzzles` holds every saved puzzle's series, nil for none.
    static func make(series: [(id: UUID, name: String)],
                     puzzles: [(seriesID: UUID?, isFinished: Bool)]) -> [SeriesEntry] {
        var inProgress: [UUID: Int] = [:]
        var finished: [UUID: Int] = [:]
        for puzzle in puzzles {
            guard let id = puzzle.seriesID else { continue }
            if puzzle.isFinished { finished[id, default: 0] += 1 } else { inProgress[id, default: 0] += 1 }
        }
        return series
            .map { SeriesEntry(id: $0.id, name: $0.name, inProgressCount: inProgress[$0.id] ?? 0,
                               finishedCount: finished[$0.id] ?? 0) }
            .sorted {
                // Ties are broken by id so the order never shuffles.
                let order = $0.name.localizedCaseInsensitiveCompare($1.name)
                if order != .orderedSame { return order == .orderedAscending }
                return $0.id.uuidString < $1.id.uuidString
            }
    }
}
