// The question before changes are thrown away.

import SwiftUI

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
