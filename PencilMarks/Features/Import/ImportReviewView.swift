// The second import step: the person checks and corrects the text that was read.

import SwiftUI

/// The recognized text in an editable box, with the action that uses it.
struct ImportReviewView: View {
    @Bindable var model: ImportModel
    let onUse: () -> Void
    let onChooseAnother: () -> Void

    @FocusState private var isEditing: Bool
    @ScaledMetric private var editorHeight = 300.0

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Check the Text")
                .font(.title2.bold())
                .accessibilityAddTraits(.isHeader)
            Text("Fix any mistakes and delete anything that is not a clue.")
            Text("You will type the categories and items on the next screen.")
            if model.skippedPages > 0 {
                Label("Only the first \(ImportDocumentReader.maxPDFPages) pages were read.",
                      systemImage: "exclamationmark.triangle")
            }
            TextEditor(text: $model.text)
                .focused($isEditing)
                .frame(height: min(editorHeight, 420))
                .scrollContentBackground(.hidden)
                .padding(8)
                .background(Color(.secondarySystemBackground), in: RoundedRectangle(cornerRadius: 10))
                .accessibilityLabel("Text from the page")
            Text("Clues found: \(model.clueCount). Each clue starts with a number or is on its own line.")
                .font(.footnote)
                .foregroundStyle(.secondary)
            Button(action: onUse) {
                Text("Use This Text")
                    .font(.headline)
                    .frame(maxWidth: .infinity, minHeight: 44)
            }
            .buttonStyle(.borderedProminent)
            .disabled(model.text.trimmed.isEmpty)
            Button(action: onChooseAnother) {
                Text("Choose Another Page")
                    .frame(maxWidth: .infinity, minHeight: 44)
            }
            .buttonStyle(.bordered)
        }
        .toolbar {
            ToolbarItemGroup(placement: .keyboard) {
                Spacer()
                Button("Done") { isEditing = false }
            }
        }
    }
}
