// The privacy policy, shown from the home screen. It comes with the app, so
// it opens without the internet.

import SwiftUI

/// The words of `PrivacyPolicy.md` with a Done button.
struct PrivacyPolicyScreen: View {
    let onClose: () -> Void
    private let policy = PolicyText.bundled()

    var body: some View {
        NavigationStack {
            Group {
                if let policy {
                    ScrollView {
                        VStack(alignment: .leading, spacing: 12) {
                            ForEach(Array(policy.blocks.enumerated()), id: \.offset) { PolicyBlock(block: $1) }
                        }
                        .padding()
                        .frame(maxWidth: 680, alignment: .leading)
                        .frame(maxWidth: .infinity)
                    }
                } else {
                    ContentUnavailableView("The privacy policy couldn't be opened", systemImage: "exclamationmark.triangle")
                }
            }
            .navigationTitle("Privacy Policy")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button("Done", action: onClose) }
            }
        }
    }
}

/// One heading, paragraph or bullet of the policy.
private struct PolicyBlock: View {
    let block: PolicyText.Block

    var body: some View {
        switch block {
        case .heading(let text):
            words(text).font(.title3.bold()).padding(.top, 12).accessibilityAddTraits(.isHeader)
        case .paragraph(let text):
            words(text)
        case .bullet(let text):
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text("•").accessibilityHidden(true)
                words(text)
            }
        }
    }

    private func words(_ markdown: String) -> some View {
        Text((try? AttributedString(markdown: markdown)) ?? AttributedString(markdown))
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
    }
}
