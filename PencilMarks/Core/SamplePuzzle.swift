// The sample puzzle that comes with the app, written for it.

import Foundation

/// The built-in sample logic grid puzzle.
enum SamplePuzzle {
    /// The sample puzzle as a draft ready to save.
    static let draft = PuzzleDraft(
        title: "Sample: The Missing Trophy",
        categories: [
            PuzzleCategory(name: "Suspect", items: ["Ada", "Ben", "Cleo"]),
            PuzzleCategory(name: "Room", items: ["Library", "Kitchen", "Garden"]),
            PuzzleCategory(name: "Time", items: ["Noon", "Dusk", "Midnight"])
        ],
        clueTexts: ["Placeholder clue."])
}
