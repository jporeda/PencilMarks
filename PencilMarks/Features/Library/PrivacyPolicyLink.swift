// The link to the privacy policy at the end of the home screen.

import SwiftUI

/// A quiet link in the middle of its own row, as tall as a finger needs.
struct PrivacyPolicyLink: View {
    let action: () -> Void

    var body: some View {
        Button("Privacy Policy", action: action)
            .font(.footnote)
            .frame(maxWidth: .infinity, minHeight: 44)
            .listRowBackground(Color.clear)
            .listRowInsets(EdgeInsets())
    }
}
