// The library: every saved puzzle, in progress and finished.

import SwiftData
import SwiftUI

/// The list of saved puzzles. Opening, adding and importing are passed in
/// so this screen does not name the screens they lead to.
struct LibraryScreen: View {
    let onOpen: (PuzzleRecord) -> Void
    let onNewPuzzle: () -> Void
    let onImportPuzzle: () -> Void

    @Query(sort: \PuzzleRecord.updatedAt, order: .reverse) private var puzzles: [PuzzleRecord]

    var body: some View {
        List(puzzles) { puzzle in
            Button(puzzle.title) { onOpen(puzzle) }
        }
        .navigationTitle("Pencil Marks")
        .toolbar {
            Button("New Puzzle", systemImage: "plus", action: onNewPuzzle)
            Button("Import", systemImage: "doc.viewfinder", action: onImportPuzzle)
        }
    }
}
