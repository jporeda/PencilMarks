// One clue in the All Clues list: its state, words, note and "..." menu.

import SwiftUI

/// The text field that has the keyboard on the All Clues page.
enum ClueListField: Hashable {
    case newClue
    case editing(Clue.ID, ClueEdit.Part)
}

/// The symbol of a clue's state: an empty circle, a half-filled one or a tick.
struct ClueStateSymbol: View {
    let state: ClueState

    var body: some View {
        Image(systemName: name)
            .foregroundStyle(color)
    }

    private var name: String {
        switch state {
        case .notDone: "circle"
        case .partlyDone: "circle.lefthalf.filled"
        case .done: "checkmark.circle.fill"
        }
    }

    private var color: Color {
        switch state {
        case .notDone: PageColor.quietText
        case .partlyDone: PageColor.readingEdge
        case .done: PageColor.solid
        }
    }
}

/// The Done and Partly Done buttons of a clue. Tapping the one that is
/// chosen sets the clue back to not done.
struct ClueStateButtons: View {
    let session: GridPuzzleSession
    let clue: Clue
    let kind: PageButtonStyle.Kind
    var isWide = false

    var body: some View {
        button("Done", symbol: "checkmark", state: .done)
        button("Partly Done", symbol: "circle.lefthalf.filled", state: .partlyDone)
    }

    private func button(_ title: String, symbol: String, state: ClueState) -> some View {
        let isChosen = clue.state == state
        return Button {
            session.setClueState(isChosen ? .notDone : state, id: clue.id)
        } label: {
            HStack(spacing: 8) {
                Image(systemName: symbol).accessibilityHidden(true)
                Text(title)
            }
        }
        .buttonStyle(PageButtonStyle(kind: isChosen ? .solid : kind, isWide: isWide))
        .accessibilityAddTraits(isChosen ? [.isSelected] : [])
    }
}

/// A single clue. At accessibility text sizes the circle and the menu have
/// their own row, so the words keep the full width.
struct ClueListRow: View {
    let session: GridPuzzleSession
    let entry: NumberedClue
    @Binding var edit: ClueEdit?
    var focus: FocusState<ClueListField?>.Binding
    /// Goes to the clue's section of the grid.
    let onRead: () -> Void
    let onDelete: () -> Void

    @Environment(\.dynamicTypeSize) private var typeSize

    private var clue: Clue { entry.clue }
    private var number: Int { entry.number }
    private var isBeingRead: Bool { session.place.clueID == clue.id }

    var body: some View {
        Group {
            if typeSize.isAccessibilitySize {
                VStack(alignment: .leading, spacing: 4) {
                    HStack {
                        circle
                        Spacer()
                        menu
                    }
                    words
                }
            } else {
                HStack(alignment: .top, spacing: 4) {
                    circle
                    words
                    menu
                }
            }
        }
        .padding(.vertical, 4)
        .listRowInsets(EdgeInsets(top: 0, leading: 8, bottom: 0, trailing: 8))
        .listRowBackground(background)
    }

    private var background: some View {
        (isBeingRead ? PageColor.reading : PageColor.card)
            .overlay(alignment: .leading) {
                if isBeingRead { PageColor.readingEdge.frame(width: 4) }
            }
    }

    // MARK: Words

    private var words: some View {
        VStack(alignment: .leading, spacing: 4) {
            if isEditing(.text) {
                editor(.text, label: "Text of clue \(number)", prompt: "Clue text")
            } else {
                clueText
            }
            if clue.state == .partlyDone {
                Text(clue.state.word).quietText().accessibilityHidden(true)
            }
            if isEditing(.note) {
                editor(.note, label: "Note on clue \(number)", prompt: "Note")
            } else if !clue.note.isEmpty {
                note
            }
            if isBeingRead {
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: 8) { stateButtons }
                    VStack(alignment: .leading, spacing: 8) { stateButtons }
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.bottom, 6)
    }

    private var stateButtons: some View {
        ClueStateButtons(session: session, clue: clue, kind: .white)
    }

    private var clueText: some View {
        Button(action: onRead) {
            Text("\(number). \(clue.text)")
                .fontWeight(isBeingRead ? .semibold : .regular)
                .foregroundStyle(clue.state == .done ? PageColor.quietText : .primary)
                .multilineTextAlignment(.leading)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                .contentShape(Rectangle())
        }
        .buttonStyle(.borderless)
        .accessibilityLabel("Clue \(number): \(clue.text)")
        .accessibilityValue(clue.state.word)
        .accessibilityHint("Goes to its section of the grid")
        .accessibilityAddTraits(isBeingRead ? [.isSelected] : [])
    }

    private var note: some View {
        Button {
            begin(.note)
        } label: {
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Image(systemName: "note.text")
                Text(clue.note).multilineTextAlignment(.leading)
            }
            .quietText()
            .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(.borderless)
        .accessibilityLabel("Note on clue \(number): \(clue.note)")
        .accessibilityHint("Edits the note")
    }

    // MARK: Editing in place

    private func editor(_ part: ClueEdit.Part, label: String, prompt: String) -> some View {
        VStack(alignment: .trailing, spacing: 4) {
            TextField(prompt, text: draft, axis: .vertical)
                .textFieldStyle(.roundedBorder)
                .focused(focus, equals: .editing(clue.id, part))
                .accessibilityLabel(label)
                .onAppear { focus.wrappedValue = .editing(clue.id, part) }
            // Not "Done", which on this page is what a clue can be.
            Button("Finish Editing", action: finish)
                .buttonStyle(PageButtonStyle(kind: .soft, isWide: false))
        }
        .padding(.top, 6)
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

    // MARK: Buttons

    private var circle: some View {
        Button {
            session.setClueState(clue.state == .done ? .notDone : .done, id: clue.id)
        } label: {
            ClueStateSymbol(state: clue.state)
                .font(.title2)
                .frame(minWidth: 44, minHeight: 44)
                .contentShape(Rectangle())
        }
        // Borderless keeps a tap on one button from pressing the whole row.
        .buttonStyle(.borderless)
        .accessibilityLabel(clue.state == .done ? "Set clue \(number) to not done" : "Set clue \(number) to done")
        .accessibilityValue(clue.state.word)
    }

    private var menu: some View {
        Menu {
            Button("Edit Clue", systemImage: "pencil") { begin(.text) }
            Button(clue.note.isEmpty ? "Add Note" : "Edit Note", systemImage: "note.text") { begin(.note) }
            if clue.state != .partlyDone {
                Button("Partly Done", systemImage: "circle.lefthalf.filled") {
                    session.setClueState(.partlyDone, id: clue.id)
                }
            }
            Button("Move Up", systemImage: "arrow.up") { move(to: number - 2) }
                .disabled(number == 1)
            Button("Move Down", systemImage: "arrow.down") { move(to: number + 1) }
                .disabled(number == session.clues.count)
            Button("Delete Clue", systemImage: "trash", role: .destructive, action: onDelete)
        } label: {
            Image(systemName: "ellipsis")
                .foregroundStyle(PageColor.link)
                .frame(minWidth: 44, minHeight: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(.borderless)
        .accessibilityLabel("More for clue \(number)")
    }

    /// `destination` counts as a list move does: before the clue at that place.
    private func move(to destination: Int) {
        session.moveClues(fromOffsets: IndexSet(integer: number - 1), toOffset: destination)
        if let newNumber = session.number(of: clue.id) {
            PageAnnouncement.say("Moved. It is now clue \(newNumber).")
        }
    }
}
