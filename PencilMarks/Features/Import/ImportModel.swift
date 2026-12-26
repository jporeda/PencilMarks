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
        case noText
        case failed(String)
    }

    /// Reads a source, reporting the page being read and the page count.
    typealias Reader = @Sendable (ImportSource, @escaping @MainActor @Sendable (Int, Int) -> Void) async throws
        -> ImportReadResult

    private(set) var step = Step.choosing
    /// The recognized text, as the person has corrected it.
    var text = ""
    private(set) var skippedPages = 0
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

    var clueCount: Int { draft.clueTexts.count }

    var draft: PuzzleDraft { ImportDraftBuilder.draft(from: text) }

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
    }

    private func show(_ result: ImportReadResult) {
        let cleaned = ImportTextCleaner.clean(result.text)
        guard !cleaned.isEmpty else {
            step = .noText
            return
        }
        text = cleaned
        readText = cleaned
        skippedPages = result.skippedPages
        step = .reviewing
    }
}
