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
            Text(isItems ? "Fix any mistakes and delete anything that is not an item." : "Fix any mistakes and delete anything that is not a clue or a statement.")
            if isNewPuzzle { Text("You will type the categories and items on the next screen.") }
            if model.skippedPages > 0 {
                Label("Only the first \(ImportDocumentReader.maxPDFPages) pages were read.",
                      systemImage: "exclamationmark.triangle")
            }
            if !isItems {
                Picker("The page has", selection: $model.contents) {
                    ForEach(PageContents.allCases) { Text($0.label).tag($0) }
                }
                .pickerStyle(.segmented)
                .frame(minHeight: 44)
                // One row whatever is chosen, so the text doesn't move. With both, it is about the clues.
                if model.contents == .statements {
                    ClueSplitMenu(split: $model.statementSplit, kind: .statement)
                } else {
                    ClueSplitMenu(split: $model.split)
                }
            }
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
                 : ClueSplitWording.found(model.clueCount, statements: model.statementCount, leftOut: model.linesLeftOut))
                .frame(maxWidth: .infinity, alignment: .leading)
                // Room for two lines, so the buttons stay put as the words change.
                .frame(minHeight: noteHeight, alignment: .top)
                .font(.footnote)
                .foregroundStyle(PageColor.quietText)
            Button(useTitle, action: onUse)
                .buttonStyle(PageButtonStyle(kind: .solid, greysWhenOff: true))
                .disabled(model.text.trimmed.isEmpty || (!isNewPuzzle && count == 0))
            Button("Choose Another Page", action: onChooseAnother)
                .buttonStyle(PageButtonStyle(kind: .soft))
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
        case .newPuzzle, .clues, .statements: false
        case .items, .category: true
        }
    }

    private var isNewPuzzle: Bool {
        if case .newPuzzle = purpose { true } else { false }
    }

    private var count: Int { isItems ? model.itemNames.count : (model.clueCount ?? 0) + (model.statementCount ?? 0) }

    /// "10 Clues", "1 Statement" or "10 Clues and 5 Statements".
    private var addedWords: String {
        let parts = [(model.clueCount, "Clue"), (model.statementCount, "Statement")].compactMap { count, word in count.map { ($0, word) } }
        let some = parts.filter { $0.0 > 0 }
        return OrganizeWording.list((some.isEmpty ? Array(parts.prefix(1)) : some).map { OrganizeWording.count($0.0, $0.1) })
    }

    private var useTitle: String {
        switch purpose {
        case .newPuzzle: "Use This Text"
        case .clues, .statements: "Add " + addedWords
        case .items, .category: count == 1 ? "Check 1 Item" : "Check \(count) Items"
        }
    }
}
