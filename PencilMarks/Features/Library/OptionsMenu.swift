// The home screen's options, which hold for every puzzle.

import SwiftUI

/// Chooses how many lines of a clue show before it scrolls.
struct OptionsMenu: View {
    @AppStorage(ClueLines.key) private var clueLines = ClueLines.usual

    var body: some View {
        Menu("Options", systemImage: "gearshape") {
            // Not a picker, which hides the section's title.
            Section("Clue Lines Before Scrolling") {
                ForEach(ClueLines.allCases) { lines in
                    Toggle(lines.title, isOn: Binding { clueLines == lines } set: { _ in clueLines = lines })
                }
            }
        }
        .menuOrder(.fixed)
    }
}
