// The form for typing in a new logic grid puzzle, or checking an imported one.

import SwiftUI

/// Edits a `PuzzleDraft` and hands it back when the person saves.
struct PuzzleSetupScreen: View {
    @State var draft: PuzzleDraft
    /// Saves the finished draft; throws with a message for the person when it can't.
    let onSave: (PuzzleDraft) throws -> Void
    let onCancel: () -> Void

    var body: some View {
        NavigationStack {
            Form {
                TextField("Puzzle name", text: $draft.title)
            }
            .navigationTitle("New Puzzle")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel", action: onCancel) }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") { try? onSave(draft) }
                }
            }
        }
    }
}
