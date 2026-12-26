// The panel of an open puzzle: its clues, results and notes, with the
// row of buttons that switches between them.

import SwiftUI

/// The parts of the panel.
enum PuzzlePanelTab: String, CaseIterable, Identifiable {
    case clues = "Clues"
    case results = "Results"
    case notes = "Notes"

    var id: String { rawValue }
}

/// How much of a narrow screen the panel takes.
enum PuzzlePanelSize {
    /// The panel is closed and the grid has the whole screen.
    case hidden
    /// The panel has the lower part of the screen and the grid the rest.
    case half
    /// The panel covers the grid.
    case full
}

/// The clues, results and notes of an open puzzle under a row of tab
/// buttons. `controls` adds buttons at the end of that row; a narrow
/// screen uses them to resize and close the panel.
struct PuzzlePanel<Controls: View>: View {
    let session: GridPuzzleSession
    @Binding var tab: PuzzlePanelTab
    @ViewBuilder var controls: Controls

    var body: some View {
        VStack(spacing: 0) {
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 8) {
                    tabButtons
                    Spacer(minLength: 0)
                    controls
                }
                VStack(alignment: .leading, spacing: 8) {
                    HStack(spacing: 8) {
                        Spacer(minLength: 0)
                        controls
                    }
                    tabButtons
                }
            }
            .padding(.horizontal)
            .padding(.vertical, 8)
            Divider()
            switch tab {
            case .clues: CluesPanel(session: session)
            case .results: ResultsTable(session: session)
            case .notes: NotesEditor(session: session)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
    }

    /// One button per tab. Buttons, not a segmented control, so the words
    /// grow with the person's text size.
    @ViewBuilder
    private var tabButtons: some View {
        ForEach(PuzzlePanelTab.allCases) { item in
            Button {
                tab = item
            } label: {
                // The hidden bold copy keeps each button the same width
                // whichever tab is chosen, so the row never re-flows.
                Text(item.rawValue)
                    .fontWeight(.semibold)
                    .hidden()
                    .overlay {
                        Text(item.rawValue)
                            .fontWeight(tab == item ? .semibold : .regular)
                    }
                    .fixedSize()
                    .padding(.horizontal, 10)
                    .frame(minHeight: 44)
                    .background(tab == item ? Color.accentColor.opacity(0.18) : Color.clear,
                                in: RoundedRectangle(cornerRadius: 10))
                    .overlay {
                        RoundedRectangle(cornerRadius: 10)
                            .strokeBorder(tab == item ? Color.accentColor : Color.secondary.opacity(0.4))
                    }
            }
            .buttonStyle(.plain)
            .accessibilityAddTraits(tab == item ? [.isSelected] : [])
        }
    }
}
