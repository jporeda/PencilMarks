// One run of making a puzzle: off the main thread, and saved once.

import Foundation
import Observation

/// The state behind `MakeSheet`. How to generate and how to save are
/// passed in, so it can be tested without a screen.
@MainActor
@Observable
final class PuzzleMaker {
    enum Phase: Equatable {
        case choosing
        case making
        /// Handed to the caller; nothing more can happen.
        case opened
    }

    typealias Generate = @Sendable () throws -> GeneratedPuzzle

    private(set) var phase = Phase.choosing
    /// Why the last try failed, or nil.
    var failure: String?

    private var run: Task<Void, Never>?

    /// Makes and saves one puzzle, then opens it.
    /// Does nothing unless the person is still choosing, so a second tap
    /// can't make a second puzzle.
    @discardableResult
    func make(_ generate: @escaping Generate,
              save: @escaping (GeneratedPuzzle) throws -> PuzzleRecord,
              open: @escaping (PuzzleRecord) -> Void) -> Task<Void, Never>? {
        guard phase == .choosing else { return nil }
        phase = .making
        failure = nil
        let task = Task {
            do {
                let puzzle = try await Task.detached(priority: .userInitiated, operation: generate).value
                // Cancelled while making: leave the library alone.
                guard !Task.isCancelled else { return }
                let record = try save(puzzle)
                phase = .opened
                open(record)
            } catch {
                guard !Task.isCancelled else { return }
                phase = .choosing
                failure = error.localizedDescription
            }
        }
        run = task
        return task
    }

    /// Stops a puzzle being made from being saved.
    func cancel() {
        run?.cancel()
    }
}
