// One run of the "Make a Puzzle" screen: the choices, making off the main
// thread, saving once, and saying when the level asked for was not reached.

import Foundation
import Observation

/// The state behind `MakePuzzleScreen`. How to generate and how to save are
/// passed in, so it can be tested without a screen.
@MainActor
@Observable
final class PuzzleMaker {
    enum Phase: Equatable {
        case choosing
        case making
        /// Saved, but at another level; waiting for the person to open it.
        case cameOut(PuzzleDifficulty)
        /// Handed to the caller; nothing more can happen.
        case opened
    }

    typealias Generate = @Sendable (GeneratorRequest) async throws -> GeneratedPuzzle

    var form = MakePuzzleForm()
    private(set) var phase = Phase.choosing
    /// Why the last try failed, or nil.
    var failure: String?

    private let generate: Generate
    private var run: Task<Void, Never>?
    private var made: PuzzleRecord?

    init(generate: @escaping Generate = { try await PuzzleMaker.generateInBackground($0) }) {
        self.generate = generate
    }

    /// Makes and saves one puzzle, then opens it, or waits in `cameOut`.
    /// Does nothing unless the person is still choosing, so a second tap
    /// can't make a second puzzle.
    @discardableResult
    func make(seed: UInt64 = .random(in: .min ... .max),
              save: @escaping (PuzzleDraft) throws -> PuzzleRecord,
              open: @escaping (PuzzleRecord) -> Void) -> Task<Void, Never>? {
        guard phase == .choosing else { return nil }
        phase = .making
        failure = nil
        let request = form.request(seed: seed)
        let generate = generate
        let task = Task {
            do {
                let puzzle = try await generate(request)
                // Cancelled while making: leave the library alone.
                guard !Task.isCancelled else { return }
                let record = try save(puzzle.draft)
                made = record
                if !puzzle.matchesRequest, let level = puzzle.grade.level, level != request.difficulty {
                    phase = .cameOut(level)
                } else {
                    finish(open)
                }
            } catch {
                guard !Task.isCancelled else { return }
                phase = .choosing
                failure = error.localizedDescription
            }
        }
        run = task
        return task
    }

    /// Opens the puzzle that came out at another level. Works once.
    func openMade(_ open: (PuzzleRecord) -> Void) {
        guard case .cameOut = phase else { return }
        finish(open)
    }

    /// Stops a puzzle being made from being saved.
    func cancel() {
        run?.cancel()
    }

    private func finish(_ open: (PuzzleRecord) -> Void) {
        guard let made else { return }
        phase = .opened
        open(made)
    }

    /// Runs the generator away from the main thread.
    nonisolated static func generateInBackground(_ request: GeneratorRequest) async throws -> GeneratedPuzzle {
        try await Task.detached(priority: .userInitiated) {
            try PuzzleGenerator.generate(request)
        }.value
    }
}
