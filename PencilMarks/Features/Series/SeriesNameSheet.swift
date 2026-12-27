// The sheet for typing one name, a series' or a list's.

import SwiftUI

/// Asks for one name. A refused name is explained under the field and the
/// sheet stays open with what was typed.
struct SeriesNameSheet: View {
    let edit: SeriesNameEdit
    /// Saves the typed name. Returns what is wrong with it, or nil when it was saved.
    let onSave: (String) -> String?
    /// Closes the sheet.
    let onClose: () -> Void

    @State private var entry: SeriesNameEntry
    @FocusState private var isTyping: Bool

    init(edit: SeriesNameEdit, startingText: String, onSave: @escaping (String) -> String?,
         onClose: @escaping () -> Void) {
        self.edit = edit
        self.onSave = onSave
        self.onClose = onClose
        _entry = State(initialValue: SeriesNameEntry(text: startingText, keepsOpen: false))
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    SeriesNameField(name: edit.fieldName, text: $entry.text, onReturn: submit)
                        .focused($isTyping)
                } footer: {
                    if let hint = edit.hint { Text(hint) }
                }
                if let problem = entry.problem {
                    Section { SeriesProblemLabel(problem: problem) }
                }
            }
            .navigationTitle(edit.title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel", action: onClose) }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save", action: submit).disabled(entry.text.trimmed.isEmpty)
                }
            }
            .onAppear { isTyping = true }
        }
    }

    /// Return, or Save. Tells VoiceOver when the name was refused.
    private func submit() {
        if entry.submit(onSave) { onClose() }
        if let problem = entry.problem {
            AccessibilityNotification.Announcement(problem).post()
        }
    }
}
