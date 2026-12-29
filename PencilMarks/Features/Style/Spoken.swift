// What the app says to a person using VoiceOver.

import SwiftUI

enum Spoken {
    /// Says it soon, and not lost under the name of the button just pressed.
    static func say(_ words: String) {
        var words = AttributedString(words)
        words.accessibilitySpeechAnnouncementPriority = .high
        AccessibilityNotification.Announcement(words).post()
    }
}
