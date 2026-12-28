// One clue or statement in the All Clues list: its state, words, note and "..." menu.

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

/// The Done button of a clue. Tapping it again sets the clue back to not done.
struct ClueDoneButton: View {
    let session: GridPuzzleSession
    let clue: Clue
    var isWide = false

    var body: some View {
        let isDone = clue.state == .done
        Button {
            session.setClueState(isDone ? .notDone : .done, id: clue.id)
        } label: {
            HStack(spacing: 8) {
                Image(systemName: "checkmark").accessibilityHidden(true)
                Text("Done")
            }
        }
        .buttonStyle(PageButtonStyle(kind: isDone ? .solid : .white, isWide: isWide))
        .changesPuzzle(session)
        .accessibilityAddTraits(isDone ? [.isSelected] : [])
    }
}

/// A single clue, or a statement with True and False in place of the circle. At accessibility text sizes the circle and the menu have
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
    /// "clue" or "statement", inside a sentence.
    private var name: String { clue.kind.name.lowercased() }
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
                editor(.text, label: "Text of \(name) \(number)", prompt: "\(clue.kind.name) text")
            } else {
                clueText
            }
            if isEditing(.note) {
                editor(.note, label: "Note on \(name) \(number)", prompt: "Note")
            } else if !clue.note.isEmpty {
                note
            }
            if clue.kind == .statement {
                StatementButtons(session: session, statement: clue, number: number)
            } else if isBeingRead { ClueDoneButton(session: session, clue: clue) }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.bottom, 6)
    }

    private var clueText: some View {
        Button(action: onRead) {
            Text("\(number). \(clue.shownText)")
                .fontWeight(isBeingRead ? .semibold : .regular)
                .foregroundStyle(clue.state == .done ? PageColor.quietText : .primary)
                .multilineTextAlignment(.leading)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                .contentShape(Rectangle())
        }
        .buttonStyle(.borderless)
        .accessibilityLabel("\(clue.kind.name) \(number): \(clue.text)")
        .accessibilityValue(clue.stateWord)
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
        .disabled(session.lock != nil)
        .accessibilityLabel("Note on \(name) \(number): \(clue.note)")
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
        // A change that came while typing can stop the puzzle being changed.
        .disabled(session.lock != nil)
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

    @ViewBuilder
    private var circle: some View {
        if clue.kind == .statement {
            StatementSymbol().frame(width: 44, height: 44)
        } else {
            doneCircle
        }
    }

    private var doneCircle: some View {
        Button {
            session.setClueState(clue.state == .done ? .notDone : .done, id: clue.id)
        } label: {
            ClueStateSymbol(state: clue.state.shown)
                .font(.title2)
                .frame(minWidth: 44, minHeight: 44)
                .contentShape(Rectangle())
        }
        // Borderless keeps a tap on one button from pressing the whole row.
        .buttonStyle(.borderless)
        .changesPuzzle(session)
        .accessibilityLabel(clue.state == .done ? "Set clue \(number) to not done" : "Set clue \(number) to done")
        .accessibilityValue(clue.state.shown.word)
    }

    private var menu: some View {
        Menu {
            Button("Edit \(clue.kind.name)", systemImage: "pencil") { begin(.text) }
            Button(clue.note.isEmpty ? "Add Note" : "Edit Note", systemImage: "note.text") { begin(.note) }
            Button("Move Up", systemImage: "arrow.up") { move(to: number - 2) }
                .disabled(!session.canMove(clue.id, by: -1))
            Button("Move Down", systemImage: "arrow.down") { move(to: number + 1) }
                .disabled(!session.canMove(clue.id, by: 1))
            Button("Delete \(clue.kind.name)", systemImage: "trash", role: .destructive, action: onDelete)
        } label: {
            Image(systemName: "ellipsis")
                .foregroundStyle(PageColor.link)
                .frame(minWidth: 44, minHeight: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(.borderless)
        // Everything in it changes the clue.
        .changesPuzzle(session)
        .accessibilityLabel("More for \(name) \(number)")
    }

    /// `destination` counts as a list move does: before the clue at that place.
    private func move(to destination: Int) {
        session.moveClues(fromOffsets: IndexSet(integer: number - 1), toOffset: destination)
        if let newNumber = session.number(of: clue.id) {
            PageAnnouncement.say("Moved. It is now \(name) \(newNumber).")
        }
    }
}
