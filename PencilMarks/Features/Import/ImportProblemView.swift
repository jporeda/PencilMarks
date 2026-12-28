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
                .foregroundStyle(.secondary)
                .accessibilityHidden(true)
            Text(title)
                .font(.title2.bold())
                .accessibilityAddTraits(.isHeader)
            Text(message)
            Button(action: onTryAgain) {
                Text("Try Another Page")
                    .font(.headline)
                    .frame(maxWidth: .infinity, minHeight: 44)
            }
            .buttonStyle(.borderedProminent)
            .tint(PageColor.solid)
            Button(action: onTypeIn) {
                Text("Type It In Instead")
                    .frame(maxWidth: .infinity, minHeight: 44)
            }
            .buttonStyle(.bordered)
        }
        .multilineTextAlignment(.center)
    }
}
