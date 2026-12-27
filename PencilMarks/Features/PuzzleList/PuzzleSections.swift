// How a list of saved puzzles is sorted into its two sections. Plain
// values, so it can be tested and rows never hold a puzzle that has been deleted.

import Foundation

/// What one row shows, copied from a saved puzzle.
struct PuzzleEntry: Identifiable, Hashable {
    var id: UUID
    var title: String
    var summary: String
    var updatedAt: Date
    var isFinished: Bool
}

/// Puzzles split into "In Progress" and "Finished",
/// each with the most recently worked on first.
struct PuzzleSections: Equatable {
    var inProgress: [PuzzleEntry]
    var finished: [PuzzleEntry]
    /// Whether there are enough finished puzzles to fold them to one row.
    var foldsFinished: Bool { finished.count > 3 }

    init(_ entries: [PuzzleEntry]) {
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
