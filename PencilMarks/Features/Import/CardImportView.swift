// Checking a category read from a page: first what couldn't be read, one
// thing at a time, then everything together.

import SwiftUI

/// Goes from the questions to the overview, and from there to the conflicts
/// with items the category has.
struct CardImportView: View {
    @State var found: CategoryImport
    /// The categories the series has. Just the one the items go to when that is decided already.
    let lists: [SeriesList]
    /// Whether the person can choose the category's name.
    let namesCategory: Bool
    /// "Category 1 of 2", when the pages have more than one.
    let place: String?
    /// Adds the items. Returns what went wrong, or nil.
    let onAdd: (CategoryImportPlan) -> String?
    /// Goes back to the text of a plain list; nil for cards.
    let onBackToText: (() -> Void)?
    /// Goes to the page's text as a plain list; nil when it came from there.
    let onReadAsList: (() -> Void)?

    init(found: CategoryImport, lists: [SeriesList], namesCategory: Bool, place: String?,
         onAdd: @escaping (CategoryImportPlan) -> String?, onBackToText: (() -> Void)?, onReadAsList: (() -> Void)?) {
        _found = State(initialValue: found)
        self.lists = lists
        self.namesCategory = namesCategory
        self.place = place
        self.onAdd = onAdd
        self.onBackToText = onBackToText
        self.onReadAsList = onReadAsList
        hasNotes = found.items.contains { !$0.notes.trimmed.isEmpty }
    }

    /// Whether the page has notes, which stays so when they are all cleared.
    private let hasNotes: Bool
    @State private var answered = 0
    @State private var plan: CategoryImportPlan?
    @State private var isSettling = false
    @State private var problem: String?

    var body: some View {
        Group {
            if found.questions.indices.contains(answered) {
                let question = found.questions[answered]
                ImportQuestionView(found: $found, question: question,
                                   number: answered + 1, count: found.questions.count,
                                   onBack: answered == 0 ? nil : { answered -= 1 },
                                   laterName: laterName(for: question),
                                   onLeaveOut: { found.leaveOut(question.subject) },
                                   onSkip: found.canSkipQuestions(from: answered) ? { found.skipQuestions(from: answered, lists: lists) } : nil,
                                   onNext: { answered += 1 })
                    .id(question.id)
            } else {
                overview
            }
        }
        .navigationDestination(isPresented: $isSettling) {
            if let plan {
                ItemConflictsView(plan: Binding { self.plan ?? plan } set: { self.plan = $0 }, category: found.category.trimmed,
                                  problem: problem, onAdd: add)
            }
        }
    }

    private func laterName(for question: CategoryImport.Question) -> String? {
        guard case .column(let id) = question.subject else { return nil }
        return found.laterName(for: id, in: lists)
    }

    // MARK: Everything together

    private var overview: some View {
        Form {
            Section {
                if let place { Text(place).font(.headline) }
                Text("Check what was read. Tap anything to change it.")
                if let problem = problem ?? found.problem { SeriesProblemLabel(problem: problem) }
            }
            if namesCategory {
                Section {
                    LabeledImportField(label: "Category name", text: $found.category)
                    if let list { Text("These are added to \(list.name), which the series has.").font(.subheadline) }
                }
            }
            if !found.columns.isEmpty {
                Section {
                    ForEach($found.columns) { $column in LabeledImportField(label: "Name", text: $column.name) }
                } header: {
                    Text("What the values tell").textCase(nil)
                }
            }
            ForEach($found.items) { $item in itemSection($item) }
            if let onBackToText {
                Section { Button("Back to the Text", action: onBackToText) }
            }
            if let onReadAsList {
                Section {
                    Button("Use the Text as a Plain List", action: onReadAsList)
                } footer: {
                    Text("For a page that isn't laid out in cards.")
                }
            }
        }
        .scrollDismissesKeyboard(.interactively)
        .toolbar {
            ToolbarItem(placement: .confirmationAction) {
                Button("Add", action: settle).disabled(found.problem != nil)
            }
        }
    }

    private func itemSection(_ item: Binding<CategoryImport.Item>) -> some View {
        Section {
            HStack(spacing: 12) {
                if let drawing = item.wrappedValue.drawing.flatMap(UIImage.init(data:)) {
                    Image(uiImage: drawing).renderingMode(.template).resizable().scaledToFit()
                        .foregroundStyle(.tint)
                        .frame(width: 40, height: 40)
                        .accessibilityLabel("Drawing from the page")
                }
                SeriesNameField(name: "Item name", text: item.name, onReturn: {}).font(.headline)
            }
            ForEach(found.columns) { column in
                LabeledImportField(label: column.name, text: Binding { item.wrappedValue.values[column.id] ?? "" }
                    set: { item.wrappedValue.values[column.id] = $0 })
            }
            if hasNotes { LabeledImportField(label: CategoryImport.notesName, text: item.notes) }
            SeriesDestructiveButton(title: "Leave Out", systemImage: "trash") {
                found.leaveOut(.item(item.wrappedValue.id))
            }
            .accessibilityLabel("Leave out \(item.wrappedValue.name)")
        }
    }

    /// The category the items go to, or nil for a new one.
    private var list: SeriesList? { lists.first { $0.name.nameKey == found.category.nameKey } }

    /// Goes to the conflicts, or adds the items at once when there are none.
    private func settle() {
        problem = nil
        let plan = CategoryImportPlan(found, into: list)
        self.plan = plan
        if plan.hasConflicts { isSettling = true } else { add() }
    }

    private func add() {
        guard let plan else { return }
        problem = onAdd(plan)
    }
}

/// A field with its label above it, which stays when something is typed.
struct LabeledImportField: View {
    let label: String?
    /// What the empty field says; the label when nil.
    var name: String?
    @Binding var text: String

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            if let label {
                Text(label).quietText()
                    .accessibilityHidden(true)
            }
            SeriesNameField(name: name ?? "Not filled in", label: label ?? name, text: $text, onReturn: {})
        }
    }
}
