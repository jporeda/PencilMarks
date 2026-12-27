// One clue on a page of its own. At the largest text sizes it is also the
// "More" page, with the buttons the grid screen has no room for.

import SwiftUI

/// One clue in full, with Done, Partly Done and its note.
struct ClueDetailPage: View {
    let session: GridPuzzleSession
    let clueID: Clue.ID
    /// Goes back to the grid.
    let onClose: () -> Void
    /// Opens the All Clues page at a tab. Given at the largest text sizes,
    /// it adds "Go to Clue ...", All Clues, Matches and Notes; nil leaves
    /// them out.
    var onOpenAllClues: ((AllCluesTab) -> Void)?

    @State private var isEditingNote = false
    @FocusState private var isTyping: Bool

    private var clue: Clue? { session.clues.first { $0.id == clueID } }

    var body: some View {
        PuzzlePageFrame(title: title, isTyping: isTyping, onClose: onClose) {
            ScrollView {
                if let clue {
                    VStack(alignment: .leading, spacing: 12) {
                        Text(clue.text)
                            .font(.title2.bold())
                            .fixedSize(horizontal: false, vertical: true)
                            .padding(.bottom, 8)
                        ClueStateButtons(session: session, clue: clue, kind: .white, isWide: true)
                        note(of: clue)
                        if let onOpenAllClues { moreButtons(onOpenAllClues) }
                    }
                    .padding(16)
                }
            }
            .scrollDismissesKeyboard(.interactively)
        }
    }

    private var title: String {
        session.number(of: clueID).map { "Clue \($0)" } ?? "Clue"
    }

    @ViewBuilder
    private func note(of clue: Clue) -> some View {
        if isEditingNote {
            VStack(alignment: .trailing, spacing: 8) {
                TextField("Note", text: Binding(get: { clue.note },
                                                set: { session.setClueNote($0, id: clueID) }), axis: .vertical)
                    .focused($isTyping)
                    .accessibilityLabel("Note on this clue")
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
                session.setClueNote(clue.note.trimmingCharacters(in: .whitespacesAndNewlines), id: clueID)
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
        }
    }

    @ViewBuilder
    private func moreButtons(_ openAllClues: @escaping (AllCluesTab) -> Void) -> some View {
        if let shortcut = session.clueShortcut {
            Button(shortcut.title) {
                session.read(shortcut.clueID)
                onClose()
            }
            .buttonStyle(PageButtonStyle(kind: .white))
        }
        Button("All Clues") { openAllClues(.clues) }.buttonStyle(PageButtonStyle(kind: .white))
        Button("Matches") { openAllClues(.matches) }.buttonStyle(PageButtonStyle(kind: .white))
        Button("Notes") { openAllClues(.notes) }.buttonStyle(PageButtonStyle(kind: .white))
    }
}
