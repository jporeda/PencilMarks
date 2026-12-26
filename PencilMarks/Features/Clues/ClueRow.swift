// One clue in the clues list: its tick, text, note, highlight and actions.

import SwiftUI

/// A single clue. At accessibility text sizes the buttons move to their own
/// row so the text keeps the full width.
struct ClueRow: View {
    let session: GridPuzzleSession
    let clue: Clue
    /// The clue's place in the list, counting from 1.
    let number: Int
    @Binding var edit: ClueEdit?
    var focus: FocusState<ClueField?>.Binding

    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        Group {
            if typeSize.isAccessibilitySize {
                VStack(alignment: .leading) {
                    HStack {
                        doneButton
                        Spacer()
                        highlightButton
                        actionsMenu
                    }
                    words
                }
            } else {
                HStack(alignment: .top, spacing: 4) {
                    doneButton
                    words.padding(.top, 11)
                    highlightButton
                    actionsMenu
                }
            }
        }
        .listRowBackground(clue.isHighlighted ? Color.yellow.opacity(0.25) : nil)
    }

    private var words: some View {
        VStack(alignment: .leading, spacing: 6) {
            if isEditing(.text) {
                editor(.text, label: "Text of clue \(number)", prompt: "Clue text")
            } else {
                Text("\(number). \(clue.text)")
                    .strikethrough(clue.isDone)
                    .foregroundStyle(clue.isDone ? .secondary : .primary)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityLabel(spokenText)
            }
            if isEditing(.note) {
                editor(.note, label: "Note on clue \(number)", prompt: "Note")
            } else if !clue.note.isEmpty {
                noteButton
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var spokenText: String {
        var parts = ["Clue \(number): \(clue.text)"]
        if clue.isDone { parts.append("done") }
        if clue.isHighlighted { parts.append("highlighted") }
        return parts.joined(separator: ", ")
    }

    private var noteButton: some View {
        Button {
            begin(.note)
        } label: {
            Label(clue.note, systemImage: "note.text")
                .font(.callout)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.leading)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                .contentShape(Rectangle())
        }
        .buttonStyle(.borderless)
        .accessibilityLabel("Note on clue \(number): \(clue.note)")
        .accessibilityHint("Edits the note")
    }

    private func editor(_ part: ClueEdit.Part, label: String, prompt: String) -> some View {
        VStack(alignment: .trailing) {
            TextField(prompt, text: draft, axis: .vertical)
                .textFieldStyle(.roundedBorder)
                .focused(focus, equals: .editing(clue.id, part))
                .accessibilityLabel(label)
                .onAppear { focus.wrappedValue = .editing(clue.id, part) }
            Button("Done", action: finish)
                .buttonStyle(.borderless)
                .frame(minWidth: 44, minHeight: 44)
                .accessibilityHint("Closes the editor")
        }
    }

    /// The field's text. Setting it saves to the puzzle straight away.
    private var draft: Binding<String> {
        Binding {
            edit?.draft ?? ""
        } set: { value in
            guard var current = edit, current.id == clue.id else { return }
            current.draft = value
            edit = current
            switch current.part {
            case .text:
                session.setClueText(current.valueToSave, id: current.id)
                // Return in a clue's text means the person has finished.
                if value.contains(where: \.isNewline) { finish() }
            case .note:
                session.setClueNote(current.valueToSave, id: current.id)
            }
        }
    }

    private var doneButton: some View {
        iconButton(clue.isDone ? "checkmark.circle.fill" : "circle", label: clue.isDone ? "Clue \(number), done. Mark as not done" : "Clue \(number), not done. Mark as done") {
            session.setClueDone(!clue.isDone, id: clue.id)
        }
        .font(.title2)
    }

    private var highlightButton: some View {
        iconButton(clue.isHighlighted ? "flag.fill" : "flag", label: "Highlight clue \(number)") {
            session.setClueHighlighted(!clue.isHighlighted, id: clue.id)
        }
        .foregroundStyle(clue.isHighlighted ? .orange : .secondary)
        .accessibilityAddTraits(clue.isHighlighted ? [.isSelected] : [])
    }

    private var actionsMenu: some View {
        Menu {
            Button("Edit Clue", systemImage: "pencil") { begin(.text) }
            Button(clue.note.isEmpty ? "Add Note" : "Edit Note", systemImage: "note.text") { begin(.note) }
            Button("Move Up", systemImage: "arrow.up") { move(to: number - 2) }
                .disabled(number == 1)
            Button("Move Down", systemImage: "arrow.down") { move(to: number + 1) }
                .disabled(number == session.clues.count)
            Button("Delete Clue", systemImage: "trash", role: .destructive) {
                if edit?.id == clue.id { finish() }
                session.deleteClue(id: clue.id)
            }
        } label: {
            Image(systemName: "ellipsis")
                .frame(minWidth: 44, minHeight: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(.borderless)
        .accessibilityLabel("More for clue \(number)")
    }

    private func iconButton(_ symbol: String, label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .frame(minWidth: 44, minHeight: 44)
                .contentShape(Rectangle())
        }
        // Borderless keeps a tap on one button from pressing the whole row.
        .buttonStyle(.borderless)
        .accessibilityLabel(label)
    }

    private func isEditing(_ part: ClueEdit.Part) -> Bool {
        edit?.id == clue.id && edit?.part == part
    }

    private func begin(_ part: ClueEdit.Part) {
        edit = ClueEdit(clue: clue, part: part)
    }

    private func finish() {
        edit = nil
        focus.wrappedValue = nil
    }

    private func move(to destination: Int) {
        session.moveClues(fromOffsets: IndexSet(integer: number - 1), toOffset: destination)
    }
}
