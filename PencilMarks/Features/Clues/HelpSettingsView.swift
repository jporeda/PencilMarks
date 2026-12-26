// The switches for the kinds of help a person can turn on for a puzzle.

import SwiftUI

/// Shows and changes the `HelpSettings` of an open puzzle.
struct HelpSettingsView: View {
    let session: GridPuzzleSession

    var body: some View {
        Form {
            Section {
                Text("""
                All help is off when you start. These switches change this puzzle only. \
                Marks added by help look lighter than your own marks. When you turn off \
                a kind of help, the marks it added are removed.
                """)
                .fixedSize(horizontal: false, vertical: true)
            }
            Section {
                HelpSwitch(title: "Fill in crosses",
                           explanation: "When you place a dot, the rest of its row and column is crossed out.",
                           isOn: binding(\.fillCrosses))
                HelpSwitch(title: "Show mistakes",
                           explanation: """
                           Squares that disagree with each other are marked, for example two dots in one row.
                           """,
                           isOn: binding(\.flagMistakes))
                HelpSwitch(title: "Copy marks between matches",
                           explanation: """
                           When a dot joins two items, the marks you have for one item are also added to the other.
                           """,
                           isOn: binding(\.carryMatches))
            }
        }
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

/// One kind of help: its name, what it does, and its switch.
private struct HelpSwitch: View {
    let title: String
    let explanation: String
    @Binding var isOn: Bool

    var body: some View {
        Toggle(isOn: $isOn) {
            VStack(alignment: .leading, spacing: 4) {
                Text(title).font(.headline)
                Text(explanation)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
            .fixedSize(horizontal: false, vertical: true)
        }
        .frame(minHeight: 44)
    }
}
