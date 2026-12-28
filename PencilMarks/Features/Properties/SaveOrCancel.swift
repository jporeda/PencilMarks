// Cancel and Save for the pages that edit a category's properties.

import SwiftUI

/// Puts Cancel and Save in the title bar in place of Back. Changes are saved
/// as they are made, so none is lost when the app closes; `onCancel` is where
/// a page puts back what it opened with.
struct SaveOrCancel: ViewModifier {
    let hasChanges: Bool
    var canSave = true
    let onCancel: () -> Void
    let onSave: () -> Void

    @State private var isAsking = false

    func body(content: Content) -> some View {
        content
            .navigationBarBackButtonHidden()
            // Swiping the sheet down would be neither of the two.
            .interactiveDismissDisabled(hasChanges)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { if hasChanges { isAsking = true } else { onCancel() } }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save", action: onSave).disabled(!canSave)
                }
            }
            .modifier(DiscardAlert(isAsking: $isAsking, onDiscard: onCancel))
    }
}

/// Asks before throwing changes away.
struct DiscardAlert: ViewModifier {
    @Binding var isAsking: Bool
    let onDiscard: () -> Void

    func body(content: Content) -> some View {
        content.alert("Discard your changes?", isPresented: $isAsking) {
            Button("Discard Changes", role: .destructive, action: onDiscard)
            Button("Keep Editing", role: .cancel) {}
        }
    }
}
