// The "Random Puzzle" sheet: choose how many categories and items.

import SwiftUI

/// `onMade` gets the saved puzzle; the caller closes the sheet and opens it.
struct MakePuzzleScreen: View {
    let onMade: (PuzzleRecord) -> Void
    let onCancel: () -> Void

    @State private var form = MakePuzzleForm()

    var body: some View {
        MakeSheet(title: "Random Puzzle", generate: { seed in
            let request = form.request(seed: seed)
            return { try PuzzleGenerator.generate(request) }
        }, save: { store, puzzle in
            try store.createMadePuzzle(from: puzzle)
        }, onMade: onMade, onCancel: onCancel) {
            Section("Grid size") {
                MakeCountStepper(label: "Categories", value: $form.categoryCount,
                                 range: GridDefinition.categoryCountRange)
                MakeCountStepper(label: "Items in each", value: $form.itemCount,
                                 range: GridDefinition.itemCountRange)
            }
        }
    }
}
