// The list of a puzzle's clues, which a person can tick off, highlight and annotate.

import SwiftUI
import UIKit

/// The text field that has the keyboard in the clues panel.
enum ClueField: Hashable {
    case newClue
    case editing(Clue.ID, ClueEdit.Part)
}

/// Shows and edits the clues of an open puzzle.
struct CluesPanel: View {
    let session: GridPuzzleSession

    @State private var newClue = ""
    @State private var isAdding = false
    @State private var edit: ClueEdit?
    @State private var isPasteEmpty = false
    @FocusState private var focus: ClueField?

    var body: some View {
        Group {
            if session.clues.isEmpty && !isAdding {
                CluesEmptyState(add: { isAdding = true }, paste: pasteClues)
            } else {
                list
            }
        }
        .onChange(of: focus) { old, new in focusMoved(from: old, to: new) }
        .onDisappear { commitNewClue() }
        .alert("Nothing to paste", isPresented: $isPasteEmpty) {
            Button("OK") {}
        } message: {
            Text("Copy the text of your clues first, then tap Paste Clues.")
        }
    }

    private var list: some View {
        List {
            Section {
                ForEach(Array(session.clues.enumerated()), id: \.element.id) { index, clue in
                    ClueRow(session: session, clue: clue, number: index + 1,
                            edit: $edit, focus: $focus)
                }
                .onDelete(perform: delete)
                .onMove { session.moveClues(fromOffsets: $0, toOffset: $1) }
            } header: {
                if !session.clues.isEmpty {
                    Text(ClueDrafts.progress(of: session.clues))
                }
            }
            Section {
                newClueRow
                Button("Paste Clues", systemImage: "doc.on.clipboard", action: pasteClues)
                    .frame(minHeight: 44)
            }
        }
        .listStyle(.insetGrouped)
        .scrollDismissesKeyboard(.interactively)
    }

    private var newClueRow: some View {
        HStack(alignment: .bottom) {
            TextField("Add a clue", text: $newClue, axis: .vertical)
                .focused($focus, equals: .newClue)
                .frame(minHeight: 44)
                .accessibilityLabel("New clue")
                .onChange(of: newClue) { _, value in
                    // Return types a line break in a wrapping field: take it as "add".
                    if value.contains(where: \.isNewline) { commitNewClue() }
                }
                .onAppear {
                    if session.clues.isEmpty { focus = .newClue }
                }
            Button(action: commitNewClue) {
                Image(systemName: "plus.circle.fill")
                    .imageScale(.large)
                    .frame(minWidth: 44, minHeight: 44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.borderless)
            .disabled(ClueDrafts.newClues(from: newClue).isEmpty)
            .accessibilityLabel("Add Clue")
        }
    }

    private func commitNewClue() {
        let added = ClueDrafts.newClues(from: newClue)
        newClue = ""
        for text in added { session.addClue(text: text) }
    }

    private func focusMoved(from old: ClueField?, to new: ClueField?) {
        switch old {
        case .newClue:
            commitNewClue()
            isAdding = false
        case let .editing(id, part):
            // Every change is already saved; this only closes the editor.
            if new != old, edit?.id == id, edit?.part == part { edit = nil }
        case nil:
            break
        }
    }

    private func delete(at offsets: IndexSet) {
        let ids = offsets.map { session.clues[$0].id }
        for id in ids {
            if edit?.id == id { edit = nil }
            session.deleteClue(id: id)
        }
    }

    private func pasteClues() {
        let added = ClueTextParser.clues(from: UIPasteboard.general.string ?? "")
        isPasteEmpty = added.isEmpty
        for text in added { session.addClue(text: text) }
    }
}

/// What the panel shows before there are any clues.
private struct CluesEmptyState: View {
    let add: () -> Void
    let paste: () -> Void

    var body: some View {
        ScrollView {
            ContentUnavailableView {
                Label("No Clues", systemImage: "text.quote")
            } description: {
                Text("Clues are optional. Add them here to tick them off as you use them.")
            } actions: {
                Button(action: add) {
                    Label("Add Clue", systemImage: "plus").frame(minHeight: 32)
                }
                .buttonStyle(.borderedProminent)
                Button(action: paste) {
                    Label("Paste Clues", systemImage: "doc.on.clipboard").frame(minHeight: 32)
                }
                .buttonStyle(.bordered)
            }
            .controlSize(.large)
        }
    }
}
