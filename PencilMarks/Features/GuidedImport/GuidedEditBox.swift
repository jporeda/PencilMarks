// The box over a page of the guided photo import that asks for words: an
// item's name and values, a category's name, a new item or category, a clue.

import SwiftUI

/// The open box (`GuidedImport.box`) with its fields, Cancel and Done. What is typed is kept
/// in the unfinished puzzle with every letter, so it is there again after the app was closed.
/// Each field has its label above it and keeps its place while it is typed in.
struct GuidedEditBox: View {
    let model: GuidedImportModel
    @FocusState private var focus: String?

    var body: some View {
        let work = model.work
        let fields = work.boxFields
        let problem = work.boxProblem(lists: model.lists)
        ZStack(alignment: .top) {
            PageColor.guidedBoxDimming.ignoresSafeArea()
                // Takes the taps meant for the page under the box.
                .contentShape(.rect)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 10) {
                Text(work.boxTitle).font(.headline).frame(maxWidth: .infinity).accessibilityAddTraits(.isHeader)
                ScrollView {
                    VStack(alignment: .leading, spacing: 10) {
                        ForEach(fields) { field in row(field, isLast: field.id == fields.last?.id) }
                    }
                }
                .scrollBounceBehavior(.basedOnSize)
                .frame(height: Self.height(of: fields))
                // The room is always there, so the buttons don't move when it says something.
                Text(problem ?? " ").font(.subheadline).foregroundStyle(PageColor.problem)
                    .lineLimit(2).minimumScaleFactor(0.8)
                    .frame(maxWidth: .infinity, minHeight: 36, alignment: .topLeading)
                    .accessibilityHidden(problem == nil)
                HStack(spacing: 10) {
                    button("Cancel", isMain: false) { model.change { $0.closeBox() } }
                    button("Done", isMain: true, action: finish)
                        .disabled(problem != nil)
                        .opacity(problem == nil ? 1 : 0.4)
                        .accessibilityHint(problem ?? "")
                }
            }
            .padding(16)
            .background(PageColor.page, in: .rect(cornerRadius: Corner.guidedBox))
            .padding(.horizontal, 20)
            .padding(.top, 56)
            .accessibilityAddTraits(.isModal)
        }
        .onAppear { focus = fields.first?.id }
    }

    /// One line for a short field and four for a long one, at most 260 points for all of them.
    private static func height(of fields: [GuidedBoxField]) -> CGFloat {
        min(fields.reduce(0) { $0 + ($1.isLong ? 132 : 62) } + CGFloat(max(fields.count - 1, 0)) * 10, 260)
    }

    private func row(_ field: GuidedBoxField, isLast: Bool) -> some View {
        let text = Binding { model.work.boxText(field) } set: { new in model.change { $0.setBoxText(new, for: field) } }
        return VStack(alignment: .leading, spacing: 2) {
            Text(field.label).font(.subheadline).foregroundStyle(PageColor.quietText).accessibilityHidden(true)
            Group {
                if field.isLong {
                    TextEditor(text: text)
                        .scrollContentBackground(.hidden)
                        .frame(height: 96)
                        .accessibilityLabel(field.label)
                } else {
                    SeriesNameField(name: field.label, label: field.label, text: text, submitLabel: isLast ? .done : .next) {
                        if isLast { finish() } else { focusAfter(field) }
                    }
                    .frame(minHeight: 28)
                }
            }
            .focused($focus, equals: field.id)
            .padding(.horizontal, 12)
            .padding(.vertical, 6)
            .background(PageColor.card, in: .rect(cornerRadius: Corner.guidedField))
        }
    }

    private func focusAfter(_ field: GuidedBoxField) {
        let fields = model.work.boxFields
        guard let index = fields.firstIndex(of: field), fields.indices.contains(index + 1) else { return }
        focus = fields[index + 1].id
    }

    /// Done. One press of Return can be reported twice; the second finds no box.
    private func finish() {
        model.change { $0.finishBox(lists: model.lists) }
    }

    private func button(_ title: String, isMain: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title).font(.body.weight(.semibold))
                .foregroundStyle(isMain ? PageColor.solidText : PageColor.link)
                .frame(maxWidth: .infinity)
                .frame(height: GuidedSize.smallButton)
                .background(isMain ? PageColor.solid : PageColor.soft, in: .capsule)
                .contentShape(.rect)
        }
        .buttonStyle(.plain)
    }
}
