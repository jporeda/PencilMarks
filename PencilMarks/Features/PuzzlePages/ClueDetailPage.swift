// The "More" page of the largest text sizes: one clue on a page of its own,
// with the buttons the grid screen has no room for.

import SwiftUI

/// One clue in full, with Done, its note and the ways to the other clues.
struct ClueDetailPage: View {
    let session: GridPuzzleSession
    let clueID: Clue.ID
    /// Goes back to the grid.
    let onClose: () -> Void
    /// Opens the All Clues page at a tab.
    let onOpenAllClues: (AllCluesTab) -> Void

    @State private var isEditingNote = false
    @FocusState private var isTyping: Bool

    private var clue: Clue? { session.clues.first { $0.id == clueID } }

    var body: some View {
        PuzzlePageFrame(title: title, isTyping: isTyping, onClose: onClose) {
            ScrollView {
                if let clue {
                    VStack(alignment: .leading, spacing: 12) {
                        Text(clue.shownText)
                            .font(.title2.bold())
                            .fixedSize(horizontal: false, vertical: true)
                            .padding(.bottom, 8)
                        if clue.kind == .statement {
                            StatementButtons(session: session, statement: clue, number: session.number(of: clueID) ?? 0)
                        } else {
                            ClueDoneButton(session: session, clue: clue, isWide: true)
                        }
                        note(of: clue)
                        moreButtons
                    }
                    .padding(16)
                }
            }
            .scrollDismissesKeyboard(.interactively)
        }
    }

    private var title: String {
        [clue?.kind.name ?? "Clue", session.number(of: clueID).map(String.init)].compactMap(\.self).joined(separator: " ")
    }

    @ViewBuilder
    private func note(of clue: Clue) -> some View {
        if isEditingNote {
            VStack(alignment: .trailing, spacing: 8) {
                TextField("Note", text: Binding(get: { clue.note },
                                                set: { session.setClueNote($0, id: clueID) }), axis: .vertical)
                    .focused($isTyping)
                    .disabled(session.lock != nil)
                    .accessibilityLabel("Note on this \(clue.kind.name.lowercased())")
                    .onAppear { isTyping = true }
                Button("Finish Editing") {
                    isTyping = false
                    isEditingNote = false
                }
                .buttonStyle(PageButtonStyle(kind: .soft, isWide: false))
            }
            .pageCard()
            .onChange(of: isTyping) { _, typing in
                guard !typing else { return }
                isEditingNote = false
                session.setClueNote(clue.note.trimmed, id: clueID)
            }
        } else {
            if !clue.note.isEmpty {
                Text(clue.note)
                    .fixedSize(horizontal: false, vertical: true)
                    .pageCard()
                    .accessibilityLabel("Note: \(clue.note)")
            }
            Button(clue.note.isEmpty ? "Add Note" : "Edit Note", systemImage: "note.text") { isEditingNote = true }
                .buttonStyle(PageButtonStyle(kind: .white))
                .changesPuzzle(session)
        }
    }

    @ViewBuilder
    private var moreButtons: some View {
        if let shortcut = session.clueShortcut {
            Button(shortcut.title) {
                session.read(shortcut.clueID)
                onClose()
            }
            .buttonStyle(PageButtonStyle(kind: .white))
        }
        Button("All Clues") { onOpenAllClues(.clues) }.buttonStyle(PageButtonStyle(kind: .white))
        Button("Matches") { onOpenAllClues(.matches) }.buttonStyle(PageButtonStyle(kind: .white))
        Button("Notes") { onOpenAllClues(.notes) }.buttonStyle(PageButtonStyle(kind: .white))
    }
}
