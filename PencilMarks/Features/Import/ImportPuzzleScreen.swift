// Brings in a puzzle from a photo, a scan or a file by reading its text on the device.

import SwiftUI

/// Reads a puzzle page and hands back a `PuzzleDraft` for the person to check.
struct ImportPuzzleScreen: View {
    let onFinish: (PuzzleDraft) -> Void
    let onCancel: () -> Void

    var body: some View {
        NavigationStack {
            Text("Import")
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) { Button("Cancel", action: onCancel) }
                }
        }
    }
}
