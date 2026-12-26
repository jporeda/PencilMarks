// The form for correcting the names in a saved puzzle: its own name and
// the names of its categories and items. The grid's size can't be changed
// here, so no mark is ever lost.

import SwiftUI

/// Edits the names of a saved puzzle and hands them back when the person saves.
struct EditNamesScreen: View {
    private let original: PuzzleDraft
    /// Saves the new names; returns false when they could not be used.
    private let onSave: (PuzzleDraft) -> Bool
    private let onCancel: () -> Void

    @State private var form: SetupForm
    @FocusState private var focus: SetupField?
    @State private var isAskingToDiscard = false

    /// `names` holds the puzzle's current names, as `PuzzleDraft(title:definition:)` makes them.
    init(names: PuzzleDraft, onSave: @escaping (PuzzleDraft) -> Bool, onCancel: @escaping () -> Void) {
        original = names
        _form = State(initialValue: SetupForm(draft: names))
        self.onSave = onSave
        self.onCancel = onCancel
    }

    var body: some View {
        NavigationStack {
            ScrollViewReader { proxy in
                Form {
                    Section {
                        SetupNameField(prompt: "Puzzle name", accessibilityName: "Puzzle name",
                                       text: $form.title, field: .title, focus: $focus) {
                            proxy.advance($focus, to: .categoryName(0))
                        }
                    } footer: {
                        // Always present, so the form doesn't jump.
                        VStack(alignment: .leading, spacing: 8) {
                            Text("Your marks, clues and notes stay as they are.")
                            Text(status)
                        }
                    }
                    ForEach(0..<form.categoryCount, id: \.self) { category in
                        SetupCategorySection(form: $form, category: category, focus: $focus) { field in
                            proxy.advance($focus, to: field.next(categoryCount: form.categoryCount,
                                                                 itemCount: form.itemCount))
                        }
                    }
                }
            }
            .scrollDismissesKeyboard(.interactively)
            .navigationTitle("Edit Names")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel", action: cancel)
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save", action: save)
                        .disabled(!form.draft.problems.isEmpty)
                }
            }
            .alert("Discard your changes?", isPresented: $isAskingToDiscard) {
                Button("Discard", role: .destructive, action: onCancel)
                Button("Keep Editing", role: .cancel) {}
            } message: {
                Text("The names will stay as they were.")
            }
        }
        .interactiveDismissDisabled(hasChanges)
    }

    private var hasChanges: Bool { form.draft.cleaned != original.cleaned }

    /// The first thing still to fix, or that there is nothing left.
    private var status: String {
        let draft = form.draft
        guard let problem = draft.problems.first else { return "Ready to save." }
        return "Before you can save: \(SetupWording.message(for: problem, in: draft))"
    }

    private func cancel() {
        guard hasChanges else {
            onCancel()
            return
        }
        focus = nil
        isAskingToDiscard = true
    }

    private func save() {
        guard hasChanges else {
            onCancel()
            return
        }
        // A refusal can't happen while Save is enabled; the form stays open if it does.
        _ = onSave(form.draft)
    }
}
