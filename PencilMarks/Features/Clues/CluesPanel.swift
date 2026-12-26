// The list of a puzzle's clues, which a person can tick off, highlight and annotate.

import SwiftUI

/// Shows and edits the clues of an open puzzle.
struct CluesPanel: View {
    let session: GridPuzzleSession

    var body: some View {
        List(session.clues) { clue in
            Text(clue.text)
        }
    }
}
