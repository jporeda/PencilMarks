// The alert for something that could not be done.

import SwiftUI

/// A separate view for an error alert, so it does not compete with a
/// screen's confirmation alert.
struct ErrorAlert: View {
    @Binding var message: String?

    var body: some View {
        Color.clear.alert("Something went wrong", isPresented: isShowing) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(message ?? "")
        }
    }

    private var isShowing: Binding<Bool> {
        Binding { message != nil } set: { if !$0 { message = nil } }
    }
}
