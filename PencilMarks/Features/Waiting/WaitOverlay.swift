// The wait indicator for work a person has to wait for.

import SwiftUI

extension View {
    /// While `words` is not nil: blocks the controls at once, and after a
    /// moment (`wait`, in seconds) dims them under a spinner with the words. Quick work shows nothing.
    func waiting(_ words: String?, after wait: Double) -> some View { modifier(WaitOverlay(words: words, wait: wait)) }
}

private struct WaitOverlay: ViewModifier {
    let words: String?
    let wait: Double
    @State private var isShown = false

    func body(content: Content) -> some View {
        content
            .disabled(words != nil)
            .accessibilityHidden(words != nil && isShown)
            .interactiveDismissDisabled(words != nil)
            .overlay {
                if let words, isShown {
                    ZStack {
                        PageColor.waitDimming.ignoresSafeArea()
                        VStack(spacing: 16) {
                            ProgressView().controlSize(.large)
                            Text(words).font(.headline).multilineTextAlignment(.center)
                        }
                        .padding(24)
                        .background(.regularMaterial, in: .rect(cornerRadius: Corner.waitBox))
                        .padding(40)
                        .accessibilityElement(children: .combine)
                        .accessibilityAddTraits(.isModal)
                    }
                }
            }
            .task(id: words) {
                isShown = false
                guard let words else { return }
                try? await Task.sleep(for: .seconds(wait))
                guard !Task.isCancelled else { return }
                isShown = true
                AccessibilityNotification.Announcement(words).post()
            }
    }
}
