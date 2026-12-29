// Small grey words, cards, and what is said aloud.

import SwiftUI

extension View {
    /// Puts the view on a white card as wide as the page.
    func pageCard() -> some View {
        padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(PageColor.card, in: RoundedRectangle(cornerRadius: Corner.pageCard))
    }

    /// Small grey words under a heading or a button.
    func quietText() -> some View {
        font(.subheadline)
            .foregroundStyle(PageColor.quietText)
            .fixedSize(horizontal: false, vertical: true)
    }
}

/// Speaks a sentence to a person using VoiceOver.
enum PageAnnouncement {
    static func say(_ text: String) {
        AccessibilityNotification.Announcement(text).post()
    }
}
