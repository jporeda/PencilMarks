// How the library sorts saved puzzles into its two sections, and names
// the series each is in. Plain values,
// so it can be tested and rows never hold a puzzle that has been deleted.

import Foundation

/// What one library row shows, copied from a saved puzzle.
struct LibraryEntry: Identifiable, Hashable {
    var id: UUID
    var title: String
    var summary: String
    var updatedAt: Date
    var isFinished: Bool
    /// The name of the series the puzzle is in, or nil when it is in none.
    var seriesName: String?
}

/// The names of the saved series, for showing which one a puzzle is in.
struct LibrarySeriesNames {
    private let names: [UUID: String]

    init(_ series: [(id: UUID, name: String)]) {
        names = Dictionary(series.map { ($0.id, $0.name) }, uniquingKeysWith: { first, _ in first })
    }

    /// The name of a puzzle's series. Nil for a puzzle in no series, and
    /// for one whose series is not saved.
    func name(for seriesID: UUID?) -> String? {
        seriesID.flatMap { names[$0] }
    }
}

/// The library's puzzles split into "In Progress" and "Finished",
/// each with the most recently worked on first.
struct LibrarySections: Equatable {
    var inProgress: [LibraryEntry]
    var finished: [LibraryEntry]

    init(_ entries: [LibraryEntry]) {
        // Ties are broken by title and id so the order never shuffles.
        let sorted = entries.sorted {
            if $0.updatedAt != $1.updatedAt { return $0.updatedAt > $1.updatedAt }
            if $0.title != $1.title { return $0.title < $1.title }
            return $0.id.uuidString < $1.id.uuidString
        }
        inProgress = sorted.filter { !$0.isFinished }
        finished = sorted.filter(\.isFinished)
    }
}
