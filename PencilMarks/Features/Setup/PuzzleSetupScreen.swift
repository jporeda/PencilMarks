// The form for typing in a new logic grid puzzle, or checking an imported one.

import SwiftUI

/// Edits a `PuzzleDraft` and hands it back when the person saves.
struct PuzzleSetupScreen: View {
    /// Saves the finished draft; throws with a message for the person when it can't.
    private let onSave: (PuzzleDraft) throws -> Void
    private let onCancel: () -> Void

    @State private var form: SetupForm
    @FocusState private var focus: SetupField?
    @State private var isAskingToDiscard = false
    @State private var saveFailure: String?
    /// Set once saved, so a second tap while the sheet closes can't save twice.
    @State private var hasSaved = false

    init(draft: PuzzleDraft, onSave: @escaping (PuzzleDraft) throws -> Void,
         onCancel: @escaping () -> Void) {
        _form = State(initialValue: SetupForm(draft: draft))
        self.onSave = onSave
        self.onCancel = onCancel
    }

    var body: some View {
        NavigationStack {
            fields
                .navigationTitle("New Puzzle")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button("Cancel", action: cancel)
                    }
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Save", action: save)
                            .disabled(!form.draft.problems.isEmpty || hasSaved)
                    }
                }
                .alert("Discard this puzzle?", isPresented: $isAskingToDiscard) {
                    Button("Discard", role: .destructive, action: onCancel)
                    Button("Keep Editing", role: .cancel) {}
                } message: {
                    Text("What you've entered will be lost.")
                }
        }
        .alert("The puzzle couldn't be saved", isPresented: isShowingSaveFailure) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(saveFailure ?? "")
        }
        .interactiveDismissDisabled(form.hasContent)
    }

    private var fields: some View {
        Form {
            Section {
                SetupNameField(prompt: "Puzzle name", accessibilityName: "Puzzle name",
                               text: $form.title, field: .title, focus: $focus) {
                    focus = SetupField.title.next(categoryCount: form.categoryCount,
                                                  itemCount: form.itemCount)
                }
            } footer: {
                // Just under the Save button. Always present, so the form doesn't jump.
                Text(status)
            }
            SetupSizeSection(form: $form)
            ForEach(0..<form.categoryCount, id: \.self) { category in
                SetupCategorySection(form: $form, category: category, focus: $focus)
            }
            SetupCluesSection(form: $form, focus: $focus, status: status)
        }
        .scrollDismissesKeyboard(.interactively)
    }

    /// The first thing still to fix, or that there is nothing left.
    private var status: String {
        let draft = form.draft
        guard let problem = draft.problems.first else { return "Ready to save." }
        return "Before you can save: \(SetupWording.message(for: problem, in: draft))"
    }

    private var isShowingSaveFailure: Binding<Bool> {
        Binding { saveFailure != nil } set: { if !$0 { saveFailure = nil } }
    }

    private func cancel() {
        guard form.hasContent else {
            onCancel()
            return
        }
        focus = nil
        isAskingToDiscard = true
    }

    private func save() {
        guard !hasSaved else { return }
        do {
            try onSave(form.draft)
            hasSaved = true
        } catch {
            focus = nil
            saveFailure = error.localizedDescription
        }
    }
}
