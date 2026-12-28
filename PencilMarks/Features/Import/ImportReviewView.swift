// The second import step: the person checks and corrects the text that was read.

import SwiftUI

/// The recognized text in an editable box, with the action that uses it.
struct ImportReviewView: View {
    let purpose: ImportPurpose
    @Bindable var model: ImportModel
    let onUse: () -> Void
    let onChooseAnother: () -> Void

    @FocusState private var isEditing: Bool
    @ScaledMetric private var editorHeight = 300.0
    @ScaledMetric(relativeTo: .footnote) private var noteHeight = 34.0

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Check the Text")
                .font(.title2.bold())
                .accessibilityAddTraits(.isHeader)
            Text(isItems ? "Fix any mistakes and delete anything that is not an item." : "Fix any mistakes and delete anything that is not a clue.")
            if isNewPuzzle { Text("You will type the categories and items on the next screen.") }
            if model.skippedPages > 0 {
                Label("Only the first \(ImportDocumentReader.maxPDFPages) pages were read.",
                      systemImage: "exclamationmark.triangle")
            }
            if !isItems { ClueSplitMenu(split: $model.split) }
            TextEditor(text: $model.text)
                .focused($isEditing)
                // It would change names it doesn't know.
                .autocorrectionDisabled(isItems)
                .frame(height: min(editorHeight, 420))
                .scrollContentBackground(.hidden)
                .padding(8)
                .background(Color(.secondarySystemBackground), in: RoundedRectangle(cornerRadius: 10))
                .accessibilityLabel("Text from the page")
            Text(isItems ? "Items found: \(count). Each item is on its own line."
                 : ClueSplitWording.found(count, leftOut: model.linesLeftOut))
                .frame(maxWidth: .infinity, alignment: .leading)
                // Room for two lines, so the buttons stay put as the words change.
                .frame(minHeight: noteHeight, alignment: .top)
                .font(.footnote)
                .foregroundStyle(.secondary)
            Button(action: onUse) {
                Text(useTitle)
                    .font(.headline)
                    .frame(maxWidth: .infinity, minHeight: 44)
            }
            .buttonStyle(.borderedProminent)
            .tint(PageColor.solid)
            .disabled(model.text.trimmed.isEmpty || (!isNewPuzzle && count == 0))
            Button(action: onChooseAnother) {
                Text("Choose Another Page")
                    .frame(maxWidth: .infinity, minHeight: 44)
            }
            .buttonStyle(.bordered)
            if !isItems { FoundCluesList(clues: model.draft.clueTexts) }
        }
        .toolbar {
            ToolbarItemGroup(placement: .keyboard) {
                Spacer()
                Button("Done") { isEditing = false }
            }
        }
    }

    private var isItems: Bool {
        switch purpose {
        case .newPuzzle, .clues: false
        case .items, .category: true
        }
    }

    private var isNewPuzzle: Bool {
        if case .newPuzzle = purpose { true } else { false }
    }

    private var count: Int { isItems ? model.itemNames.count : model.clueCount }

    private var useTitle: String {
        switch purpose {
        case .newPuzzle: "Use This Text"
        case .clues: count == 1 ? "Add 1 Clue" : "Add \(count) Clues"
        case .items, .category: count == 1 ? "Check 1 Item" : "Check \(count) Items"
        }
    }
}
