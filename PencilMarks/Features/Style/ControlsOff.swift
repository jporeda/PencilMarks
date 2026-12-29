// Whether the puzzle screen's controls are off for a moment. Here because views
// of two features draw themselves by it.

import SwiftUI

extension EnvironmentValues {
    /// The controls are off while a section is chosen, or while Undo shows what it would change, and drawn grey in
    /// the same place.
    @Entry var areControlsOff = false
}

/// A button drawn as its label says, as `.plain` does. That one also fades what is disabled, which
/// would make a control that is grey for a moment too faint to read, and the clue's words with it.
struct ControlButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View { Look(configuration: configuration) }

    private struct Look: View {
        let configuration: Configuration
        @Environment(\.isEnabled) private var isEnabled
        @Environment(\.areControlsOff) private var areControlsOff

        var body: some View {
            configuration.label.opacity(isEnabled || areControlsOff ? configuration.isPressed ? 0.75 : 1 : 0.5)
        }
    }
}
