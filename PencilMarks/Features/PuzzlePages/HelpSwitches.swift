// "While You Play": the three kinds of help a person can leave on.

import SwiftUI

/// The switches for a puzzle's `HelpSettings`, at the foot of the Help page.
struct HelpSwitches: View {
    let session: GridPuzzleSession

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            row("Fill in crosses",
                "When you mark a match, the rest of its row and column is crossed out.",
                \.fillCrosses)
            Divider()
            row("Show mistakes",
                "Squares that disagree with each other are marked, for example two matches in one row.",
                \.flagMistakes)
            Divider()
            row("Copy marks between matches",
                "When two names are a match, the marks you have for one are also added to the other.",
                \.carryMatches)
        }
        .pageCard()
    }

    private func row(_ title: String, _ explanation: String,
                     _ kind: WritableKeyPath<HelpSettings, Bool>) -> some View {
        Toggle(isOn: binding(kind)) {
            VStack(alignment: .leading, spacing: 2) {
                Text(title).fixedSize(horizontal: false, vertical: true)
                Text(explanation).quietText()
            }
        }
        .frame(minHeight: 44)
        .disabled(session.lock != nil)
    }

    private func binding(_ kind: WritableKeyPath<HelpSettings, Bool>) -> Binding<Bool> {
        Binding {
            session.help[keyPath: kind]
        } set: { isOn in
            var help = session.help
            help[keyPath: kind] = isOn
            session.setHelp(help)
        }
    }
}
