// One thing on a page that couldn't be read or understood, for the person to say.

import SwiftUI

/// Shows the words as they are on the page and a field with the best guess.
struct ImportQuestionView: View {
    @Binding var found: CategoryImport
    let question: CategoryImport.Question
    let number: Int
    let count: Int
    /// Goes to the question before; nil on the first.
    let onBack: (() -> Void)?
    /// The name the values get until the person gives them one; nil for any other question.
    let laterName: String?
    let onLeaveOut: () -> Void
    /// Goes on without answering this and the questions after it; nil when that isn't offered.
    let onSkip: (() -> Void)?
    let onNext: () -> Void

    @State private var isDone = false
    @FocusState private var isTyping: Bool
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        Form {
            Section {
                VStack(alignment: .leading, spacing: 8) {
                    Text("\(number) of \(count) to check").font(.subheadline)
                    Text(title).font(.title3.bold()).accessibilityAddTraits(.isHeader)
                        .fixedSize(horizontal: false, vertical: true)
                    // One height, so nothing moves from one question to the next.
                    if typeSize.isAccessibilitySize {
                        shown
                    } else {
                        ScrollView { shown.frame(maxWidth: .infinity, alignment: .leading) }
                            .scrollBounceBehavior(.basedOnSize)
                            .frame(height: 132)
                    }
                }
                SeriesNameField(name: placeholder, text: $found[question.subject], submitLabel: .next, onReturn: goOn)
                    .focused($isTyping)
            }
            // Right under the field, where the keyboard doesn't cover it.
            Section {
                if let laterName {
                    Button("Name It Later", systemImage: "clock") {
                        found[question.subject] = laterName
                        goOn()
                    }
                }
                if isValue {
                    Button("Leave It Blank", systemImage: "square.dashed", action: onLeaveOut)
                } else if question.subject != .category {
                    SeriesDestructiveButton(title: leaveOutTitle, systemImage: "trash", action: onLeaveOut)
                }
                if let onSkip { Button("Skip the Rest", systemImage: "forward.end", action: onSkip) }
                if let onBack { Button("Back to the One Before", systemImage: "arrow.uturn.backward", action: onBack) }
            } footer: {
                VStack(alignment: .leading, spacing: 8) {
                    if onSkip != nil { Text("Skip the Rest keeps what was read, and leaves blank what couldn't be read.") }
                    if let laterName { Text("\(ImportQuestionWording.keptEitherWay(category: found.category, count: found.items.count)) With Name It Later the values are added as “\(laterName)”. You can change that name in the category's Properties.") }
                }
            }
        }
        .listSectionSpacing(16)
        .onAppear { isTyping = true }
        .toolbar {
            ToolbarItem(placement: .confirmationAction) { Button("Next", action: goOn).disabled(isEmpty) }
        }
    }

    /// What the page has there, in words and as a picture.
    private var shown: some View {
        VStack(alignment: .leading, spacing: 8) {
            if let detail { Text(detail).fixedSize(horizontal: false, vertical: true) }
            if let picture = question.picture.flatMap(UIImage.init(data:)) {
                Image(uiImage: picture).resizable().scaledToFit()
                    .frame(maxWidth: .infinity, maxHeight: 80)
                    .accessibilityHidden(true)
            }
        }
    }

    private var isValue: Bool { if case .value = question.subject { true } else { false } }

    /// Whether an answer is missing. A value can stay blank.
    private var isEmpty: Bool { !isValue && found[question.subject].trimmed.isEmpty }

    private func goOn() {
        // One press of Return can be reported twice.
        guard !isEmpty, !isDone else { return }
        isDone = true
        onNext()
    }

    private var title: String {
        switch question.subject {
        case .category: "What is this category called?"
        case .item: "What is this item called?"
        case .value: "What does this say?"
        case .column(let column): ImportQuestionWording.title(values: values(of: column))
        }
    }

    /// What the page says in one column, in the order of the items.
    private func values(of column: CategoryImport.Column.ID) -> [String] {
        found.items.compactMap { $0.values[column] }
    }

    private var detail: String? {
        switch question.subject {
        case .category, .item: question.printed.map { $0.isEmpty ? "The page has something here that can't be read." : "The page seems to say “\($0)”." }
        case .value(let item, let column): "\(or(found[.column(column)], "A value")) for \(or(found[.item(item)], "an item"))."
        case .column(let column):
            ImportQuestionWording.detail(category: found.category, values: values(of: column)) + "\n"
                + found.items.compactMap { item in item.values[column].map { "\(or(item.name, "An item")): \($0)" } }.joined(separator: ". ")
        }
    }

    private func or(_ text: String, _ other: String) -> String { text.trimmed.isEmpty ? other : text }

    private var placeholder: String {
        switch question.subject {
        case .category: "Category name"
        case .item: "Item name"
        case .value: "Value"
        case .column: "Name"
        }
    }

    private var leaveOutTitle: String {
        switch question.subject {
        case .category, .item, .value: "Leave Out This Item"
        case .column(let column): ImportQuestionWording.leaveOutTitle(values: values(of: column))
        }
    }
}
