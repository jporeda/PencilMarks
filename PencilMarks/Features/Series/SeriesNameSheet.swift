// The sheet for typing one name: a series', a list's, or a name in a list.

import SwiftUI

/// Asks for one name. A refused name is explained under the field and the
/// sheet stays open with what was typed. A sheet that adds names to a list
/// stays open after each one, so several can be typed in a row.
struct SeriesNameSheet: View {
    let edit: SeriesNameEdit
    /// Saves the typed name. Returns what is wrong with it, or nil when it was saved.
    let onSave: (String) -> String?
    /// Removes what is being renamed, for an edit that can.
    let onRemove: () -> Void
    /// Closes the sheet.
    let onClose: () -> Void

    @State private var entry: SeriesNameEntry
    @FocusState private var isTyping: Bool

    init(edit: SeriesNameEdit, startingText: String, onSave: @escaping (String) -> String?,
         onRemove: @escaping () -> Void, onClose: @escaping () -> Void) {
        self.edit = edit
        self.onSave = onSave
        self.onRemove = onRemove
        self.onClose = onClose
        _entry = State(initialValue: SeriesNameEntry(text: startingText, keepsOpen: edit.addsSeveral))
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    SeriesNameField(name: edit.fieldName, text: $entry.text,
                                    submitLabel: edit.addsSeveral ? .next : .done, onReturn: submit)
                        .focused($isTyping)
                } footer: {
                    if let hint = edit.hint { Text(hint) }
                }
                // Above the lines that come and go, so it never moves under a finger.
                if edit.addsSeveral {
                    Section { Button("Add Another", systemImage: "plus", action: submit) }
                }
                if let problem = entry.problem {
                    Section { SeriesProblemLabel(problem: problem) }
                }
                if let added = entry.addedText {
                    Section { Text(added).fixedSize(horizontal: false, vertical: true) }
                }
                if edit.canRemove {
                    Section { SeriesDestructiveButton(title: "Remove from List", systemImage: "trash", action: onRemove) }
                }
            }
            .navigationTitle(edit.title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel", action: onClose) }
                ToolbarItem(placement: .confirmationAction) {
                    Button(edit.addsSeveral ? "Done" : "Save", action: confirm)
                }
            }
            .onAppear { isTyping = true }
        }
    }

    /// Return, or Add Another.
    private func submit() {
        let before = entry
        if entry.submit(onSave) { onClose() }
        announce(since: before)
    }

    /// Save, or Done.
    private func confirm() {
        let before = entry
        if entry.confirm(onSave) { onClose() }
        announce(since: before)
    }

    /// Tells VoiceOver what a save came to: the problem, or the name added.
    private func announce(since before: SeriesNameEntry) {
        if let problem = entry.problem {
            AccessibilityNotification.Announcement(problem).post()
        } else if entry.added.count > before.added.count, let name = entry.added.last {
            AccessibilityNotification.Announcement("Added \(name)").post()
        }
    }
}

/// A name field that wraps instead of cutting a long name off, and calls
/// `onReturn` for the Return key instead of adding a line.
struct SeriesNameField: View {
    let name: String
    @Binding var text: String
    /// What the keyboard's Return key says.
    var submitLabel: SubmitLabel = .done
    let onReturn: () -> Void

    var body: some View {
        TextField(name, text: singleLineText, axis: .vertical)
            .submitLabel(submitLabel)
            .textInputAutocapitalization(.sentences)
            .autocorrectionDisabled()
            .onSubmit(onReturn)
            .accessibilityLabel(name)
    }

    /// A wrapping field may type a line break for Return instead of submitting.
    private var singleLineText: Binding<String> {
        Binding {
            text
        } set: { new in
            let result = SeriesNameText.singleLine(new, was: text)
            text = result.text
            if result.pressedReturn { onReturn() }
        }
    }
}

/// What is wrong with a name, in the form's own row so it wraps.
struct SeriesProblemLabel: View {
    let problem: String

    var body: some View {
        Label {
            Text(problem)
        } icon: {
            Image(systemName: "exclamationmark.triangle.fill").foregroundStyle(.red)
        }
        .fixedSize(horizontal: false, vertical: true)
        .accessibilityElement(children: .combine)
    }
}

/// A button that removes or deletes something, red all over: in a form a
/// destructive button's words are red but its symbol takes the tint.
struct SeriesDestructiveButton: View {
    let title: String
    let systemImage: String
    let action: () -> Void

    var body: some View {
        Button(role: .destructive, action: action) {
            Label(title, systemImage: systemImage).foregroundStyle(.red)
        }
        .tint(.red)
    }
}
