// The sample puzzle that comes with the app, written for it. Only the puzzle
// is here: the app never holds the answer.

import Foundation

/// The built-in sample logic grid puzzle.
enum SamplePuzzle {
    /// The sample puzzle as a draft ready to save.
    static let draft = PuzzleDraft(
        title: "Sample: The Old House",
        categories: [
            PuzzleCategory(name: "Guest", items: ["Nora", "Omar", "Priya", "Theo"]),
            PuzzleCategory(name: "Room", items: ["Attic", "Cellar", "Kitchen", "Study"]),
            PuzzleCategory(name: "Thing found", items: ["Button", "Coin", "Feather", "Map"]),
            PuzzleCategory(name: "Time", items: ["1 pm", "2 pm", "3 pm", "4 pm"])
        ],
        clueTexts: [
            "Theo found the map.",
            "The button was found in the cellar.",
            "Theo searched one hour after the person who found the coin.",
            "Priya searched one hour before the person who searched the attic.",
            "Theo searched earlier than Nora.",
            "Nora searched the attic or the kitchen.",
            "Omar searched later than the person who found the feather."
        ])
}
