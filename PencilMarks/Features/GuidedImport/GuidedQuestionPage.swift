// One thing a photo of a category left unclear, in the guided photo import.
// The question itself is the one the category import asks (`ImportQuestionView`).

import SwiftUI

/// Asks the open question of a category, with the best reading filled in. What is typed is
/// kept with every letter and taken on Next. Give it the question's id as its `id`, so each
/// question starts with its own words.
struct GuidedQuestionPage: View {
    let model: GuidedImportModel
    let id: GuidedCategory.ID
    let question: CategoryImport.Question
    /// Asks to start the puzzle over.
    let onStartOver: () -> Void
    /// Goes to the clues, with the category still to check; nil when that can't be done yet.
    let onClues: (() -> Void)?

    /// The category as read, with what is typed for this question.
    @State private var found: CategoryImport
    /// Names what is typed for this question and no other, in `GuidedImport.typed`.
    private var typedKey: String { GuidedImport.typedKey(for: question) }

    init(model: GuidedImportModel, category: GuidedCategory, question: CategoryImport.Question, onStartOver: @escaping () -> Void, onClues: (() -> Void)?) {
        self.model = model
        self.onStartOver = onStartOver
        self.onClues = onClues
        id = category.id
        self.question = question
        var found = category.found
        if let typed = model.work.typed[GuidedImport.typedKey(for: question)] { found[question.subject] = typed }
        _found = State(initialValue: found)
    }

    var body: some View {
        let category = model.work.category(id)
        let answered = category?.answered ?? 0
        let onBack: (() -> Void)? = answered == 0 ? nil : { back() }
        let subject = question.subject
        NavigationStack {
            ImportQuestionView(found: $found, question: question, number: answered + 1, count: category?.found.questions.count ?? 1,
                               onBack: onBack, laterName: laterName, onLeaveOut: { leaveOut() },
                               onSkip: category?.found.canSkipQuestions(from: answered) == true ? { skip() } : nil, onNext: { next() })
                .navigationTitle("Check " + model.work.label(for: id))
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button("Back", systemImage: "chevron.backward") { leave() }
                    }
                    // A menu, since the title has a category's name and needs the room.
                    ToolbarItem(placement: .primaryAction) {
                        Menu("More", systemImage: "ellipsis") {
                            if let onClues { Button("Go to Clues", systemImage: "list.bullet", action: onClues) }
                            Button("Start Over", systemImage: "arrow.counterclockwise", role: .destructive, action: onStartOver)
                        }
                    }
                }
        }
        .onChange(of: found[subject]) { _, text in keep(text) }
    }

    private func leave() {
        model.change { $0.place = .puzzle }
    }

    private func keep(_ text: String) {
        let key = typedKey
        model.change { $0.typed[key] = text }
    }

    private var laterName: String? {
        guard case .column(let column) = question.subject else { return nil }
        return found.laterName(for: column, in: model.lists)
    }

    private func back() {
        let key = typedKey
        model.change { work in
            work.typed[key] = nil
            work.edit(id) { $0.answered = max($0.answered - 1, 0) }
        }
    }

    /// Leaves out what the question is about. An item keeps its row on the category's page, struck through.
    private func leaveOut() {
        let subject = question.subject, key = typedKey
        model.change { work in
            work.typed[key] = nil
            work.edit(id) { $0.leaveOut(subject) }
            Self.goOn(in: &work, id)
        }
    }

    /// Goes on without the answers that are left, with what is typed here.
    private func skip() {
        let subject = question.subject, text = found[subject], key = typedKey, lists = model.lists
        model.change { work in
            work.typed[key] = nil
            work.edit(id) {
                $0.setText(text, for: subject)
                $0.skipQuestions(lists: lists)
            }
            Self.goOn(in: &work, id)
        }
    }

    private func next() {
        let subject = question.subject, text = found[subject], key = typedKey
        model.change { work in
            work.typed[key] = nil
            work.edit(id) {
                $0.setText(text, for: subject)
                $0.answered += 1
            }
            Self.goOn(in: &work, id)
        }
    }

    /// After the last question comes the category's page.
    private static func goOn(in work: inout GuidedImport, _ id: GuidedCategory.ID) {
        if let category = work.category(id), category.openQuestion == nil { work.place = .category(id) }
    }
}

/// Pages of the guided photo import that only tell something, above their dock.
enum GuidedNotice {
    /// A photo that gave nothing to check. `reason` is nil when no words were found.
    static func nothingRead(reason: String?) -> GuidedMessage {
        if let reason { return GuidedMessage(symbol: "photo", title: "The photo couldn’t be read", text: reason) }
        return GuidedMessage(symbol: "photo", title: "No words found",
                             text: "Hold the phone flat over the page, in good light, close enough to fill the frame.")
    }

    static func looksLikeClues(lineCount: Int) -> GuidedMessage {
        GuidedMessage(symbol: "list.bullet", title: "This looks like clues",
                      text: "\(lineCount) numbered lines were found, and no category.")
    }

    static func cantBeOpened(series: String) -> GuidedMessage {
        GuidedMessage(symbol: "photo", title: "This puzzle can’t be opened",
                      text: "What you did is still on this iPhone, but the app can’t read it. An update of the app may help. Start Over removes it. \(series.isEmpty ? "The series" : series) is as it was.")
    }
}
