// Says that a change to the open puzzle couldn't be saved.

import SwiftUI

extension View {
    /// Shows the session's `saveError` until the person has read it. The grid
    /// and the pages over it each have this, since a screen that is covered
    /// can't show an alert: `isCovered` keeps the one underneath quiet.
    func saveErrorAlert(for session: GridPuzzleSession, isCovered: Bool = false) -> some View {
        let isShown = Binding { !isCovered && session.saveError != nil } set: { if !$0 { session.acknowledgeSaveError() } }
        return alert("Couldn't save", isPresented: isShown, presenting: session.saveError) { _ in
            Button("OK") {}
        } message: { message in
            Text(message)
        }
    }
}
