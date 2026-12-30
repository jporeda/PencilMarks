// The home screen's options, which hold for the whole app.

import SwiftUI

/// Says whether the puzzles are kept in iCloud, and chooses between light and dark
/// and how many lines of a clue show before it scrolls.
struct OptionsMenu: View {
    @AppStorage(SavedSetting.appearance) private var appearance = Appearance.usual
    @AppStorage(SavedSetting.clueLines) private var clueLines = ClueLines.usual
    /// Nil in a preview or a test that shows the screen alone.
    @Environment(CloudStatus.self) private var cloud: CloudStatus?

    var body: some View {
        Menu("Options", systemImage: "gearshape") {
            // Only to read: a button that can't be tapped.
            if let line = cloud?.state?.line {
                Section { Button(line) {}.disabled(true) }
            }
            // Not pickers, which hide the sections' titles.
            Section("Appearance") {
                ForEach(Appearance.allCases) { choice in
                    Toggle(choice.title, isOn: Binding { appearance == choice } set: { _ in appearance = choice })
                }
            }
            Section("Clue Lines Before Scrolling") {
                ForEach(ClueLines.allCases) { lines in
                    Toggle(lines.title, isOn: Binding { clueLines == lines } set: { _ in clueLines = lines })
                }
            }
        }
        .menuOrder(.fixed)
    }
}
