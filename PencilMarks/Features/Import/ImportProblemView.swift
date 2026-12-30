// Shown when a page had no text or could not be read, with the ways forward.

import SwiftUI

/// A plain explanation, then "try another" or "type it in".
struct ImportProblemView: View {
    let title: String
    let message: String
    let onTryAgain: () -> Void
    let onTypeIn: () -> Void

    var body: some View {
        VStack(spacing: 16) {
            Image(systemName: "text.magnifyingglass")
                .font(.largeTitle)
                .foregroundStyle(PageColor.quietText)
                .accessibilityHidden(true)
            Text(title)
                .font(.title2.bold())
                .accessibilityAddTraits(.isHeader)
            Text(message)
            Button("Try Another Page", action: onTryAgain).buttonStyle(PageButtonStyle(kind: .solid))
            Button("Type It In Instead", action: onTypeIn).buttonStyle(PageButtonStyle(kind: .soft))
        }
        .multilineTextAlignment(.center)
    }
}
