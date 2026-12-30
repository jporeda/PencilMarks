// The state of one import: which step the person is on, and the text being checked.

import Foundation
import Observation

/// Drives `ImportPuzzleScreen`: reads what was chosen and holds the result.
@MainActor @Observable
final class ImportModel {
    /// The step the screen shows.
    enum Step: Equatable {
        /// Choosing where the page comes from.
        case choosing
        /// Reading; `page` and `count` are 0 while the file is being fetched.
        case reading(page: Int, count: Int)
        case reviewing
        /// Checking the category at this place in `pages`.
        case checkingCards(Int)
        case noText
        case failed(String)
    }

    /// Reads a source, reporting the page being read and the page count.
    typealias Reader = @Sendable (ImportSource, @escaping @MainActor @Sendable (Int, Int) -> Void) async throws
        -> ImportReadResult

    private(set) var step = Step.choosing
    /// The recognized text, as the person has corrected it.
    var text = ""
    /// How the clues in the text are told apart: as found, or as the person chose.
    var split = ClueSplit.lines
    /// The same for the statements.
    var statementSplit = ClueSplit.names
    /// What the text is: as found, or as the person chose.
    var contents = PageContents.clues
    /// The person asked for statements, so a page without headings is taken to be them.
    var wantsStatements = false
    private(set) var skippedPages = 0
    /// What the pages laid out in cards say, one for each heading.
    private(set) var pages: [PageCards] = []
    /// Whether to look for cards. Only a category has them.
    var readsCards = false
    private var readText = ""
    /// Numbers each request, so only the newest one may change the screen.
    private var request = 0
    private var task: Task<Void, Never>?
    private let reader: Reader

    init(reader: @escaping Reader = { try await ImportDocumentReader().read($0, progress: $1) }) {
        self.reader = reader
    }

    /// Whether the person has changed the recognized text.
    var hasEdits: Bool { step == .reviewing && text != readText }

    /// How many clues the text has; nil when it is all statements.
    var clueCount: Int? { contents == .statements ? nil : draft.clueTexts.count { Clue.statementWords(of: $0) == nil } }

    /// How many statements the text has; nil when it is all clues.
    var statementCount: Int? { contents == .clues ? nil : draft.clueTexts.count { Clue.statementWords(of: $0) != nil } }

    /// The names in the text, one from each line, or from a line of several with commas.
    var itemNames: [String] { PastedNames.names(in: text) ?? [text.trimmed].filter { !$0.isEmpty } }

    var draft: PuzzleDraft { ImportDraftBuilder.draft(from: text, as: contents, split: split, statementSplit: statementSplit) }

    /// Lines above the first number, bullet or name, which are used for nothing but the title.
    var linesLeftOut: ClueSplitWording.LeftOut {
        let title = draft.title
        let parts = PageParts(text, as: contents)
        return .init(clues: split.linesLeftOut(of: parts.clues).filter { $0 != title },
                     statements: statementSplit.linesLeftOut(of: parts.statements).filter { $0 != title })
    }

    /// Reads what `load` produces; a nil result means nothing was chosen.
    @discardableResult
    func start(_ load: @escaping @Sendable () async throws -> ImportSource?) -> Task<Void, Never> {
        task?.cancel()
        request += 1
        let current = request
        step = .reading(page: 0, count: 0)
        let reader = reader
        let newTask = Task {
            do {
                guard let source = try await load() else {
                    if current == request { step = .choosing }
                    return
                }
                let result = try await reader(source) { page, count in
                    guard current == self.request else { return }
                    self.step = .reading(page: page, count: count)
                }
                guard current == request else { return }
                show(result)
            } catch is CancellationError {
                if current == request { step = .choosing }
            } catch {
                if current == request { step = .failed(error.localizedDescription) }
            }
        }
        task = newTask
        return newTask
    }

    /// Reports a problem found before any reading started.
    func fail(_ message: String) {
        startOver()
        step = .failed(message)
    }

    /// Stops any reading and returns to the choices, discarding the text.
    func startOver() {
        task?.cancel()
        request += 1
        step = .choosing
        text = ""
        readText = ""
        skippedPages = 0
        pages = []
    }

    /// Goes to the text of pages that were read as cards.
    func readAsList() { step = .reviewing }

    /// Goes to the next category. Returns false after the last.
    func checkNextCards() -> Bool {
        guard case .checkingCards(let index) = step, pages.indices.contains(index + 1) else { return false }
        step = .checkingCards(index + 1)
        return true
    }

    private func show(_ result: ImportReadResult) {
        let cleaned = ImportTextCleaner.clean(result.text)
        guard !cleaned.isEmpty else {
            step = .noText
            return
        }
        text = cleaned
        readText = cleaned
        contents = .found(in: cleaned)
        if wantsStatements, contents == .clues { contents = .statements }
        let parts = PageParts(cleaned, as: contents)
        // The text as clues too, so that the rule is right when the person says that is what it is.
        split = .found(in: contents == .both ? parts.clues : PageParts(cleaned, as: .clues).clues)
        statementSplit = .found(inStatements: contents == .clues ? parts.clues : parts.statements)
        skippedPages = result.skippedPages
        pages = readsCards ? Self.joined(result.cards) : []
        for index in pages.indices { pages[index].markUnknownWords(KnownWords().contains) }
        step = pages.isEmpty ? .reviewing : .checkingCards(0)
    }

    /// A page without a heading, or with the same one, goes on from the page before.
    private static func joined(_ pages: [PageCards]) -> [PageCards] {
        pages.reduce(into: []) { result, page in
            if let last = result.last, page.heading == nil || page.heading?.text.nameKey == last.heading?.text.nameKey {
                result[result.count - 1].cards += page.cards
            } else {
                result.append(page)
            }
        }
    }
}
