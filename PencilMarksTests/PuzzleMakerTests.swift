// Tests saving a made puzzle, and the run behind the "Make a Puzzle"
// screen: once only, cancel, failure and a level that was not reached.

import Foundation
import SwiftData
import Testing
@testable import PencilMarks

@MainActor
struct PuzzleMakerTests {
    private func makeStore() throws -> (ModelContainer, PuzzleStore) {
        let container = try PuzzleStore.makeContainer(inMemory: true)
        return (container, PuzzleStore(context: container.mainContext))
    }

    private func saved(_ store: PuzzleStore) throws -> [PuzzleRecord] {
        try store.context.fetch(FetchDescriptor<PuzzleRecord>())
    }

    @Test func twoMakesOfOneTitleGetDifferentTitles() throws {
        let (container, store) = try makeStore()
        defer { withExtendedLifetime(container) {} }
        let first = try store.createMadePuzzle(from: SamplePuzzle.draft)
        let second = try store.createMadePuzzle(from: SamplePuzzle.draft)
        #expect(second.title == "\(first.title) 2")
        #expect(try saved(store).count == 2)
    }

    @Test func aSecondTapMakesOnePuzzleAndOpensIt() async throws {
        let (container, store) = try makeStore()
        defer { withExtendedLifetime(container) {} }
        let maker = PuzzleMaker()
        var opened: [String] = []
        let save: (PuzzleDraft) throws -> PuzzleRecord = { try store.createMadePuzzle(from: $0) }
        let run = maker.make(seed: 1, save: save) { opened.append($0.title) }
        #expect(maker.phase == .making)
        #expect(maker.make(seed: 2, save: save) { opened.append($0.title) } == nil)
        await run?.value
        #expect(try saved(store).count == 1)
        #expect(opened.count == 1)
        #expect(maker.phase == .opened)
    }

    @Test func cancellingSavesNothing() async throws {
        let (container, store) = try makeStore()
        defer { withExtendedLifetime(container) {} }
        let maker = PuzzleMaker()
        var opened = 0
        let run = maker.make(seed: 1, save: { try store.createMadePuzzle(from: $0) }, open: { _ in opened += 1 })
        maker.cancel()
        await run?.value
        #expect(try saved(store).isEmpty)
        #expect(opened == 0)
    }

    @Test func aFailedSaveSaysWhyAndCanBeTriedAgain() async throws {
        let maker = PuzzleMaker()
        let run = maker.make(seed: 1, save: { _ in throw PuzzleStoreError(message: "No room.") }, open: { _ in })
        await run?.value
        #expect(maker.failure == "No room.")
        #expect(maker.phase == .choosing)
    }

    @Test func anotherLevelIsSavedSaidAndOpenedOnce() async throws {
        let (container, store) = try makeStore()
        defer { withExtendedLifetime(container) {} }
        // An easy puzzle handed back for a hard request.
        let easy = try PuzzleGenerator.generate(MakePuzzleForm().request(seed: 1))
        let maker = PuzzleMaker { _ in
            GeneratedPuzzle(draft: easy.draft, clues: easy.clues, grade: easy.grade,
                            matchesRequest: false, attempts: 1, themeID: easy.themeID)
        }
        maker.form.choose(.hard)
        var opened = 0
        let run = maker.make(seed: 1, save: { try store.createMadePuzzle(from: $0) }, open: { _ in opened += 1 })
        await run?.value
        #expect(maker.phase == .cameOut(.easy))
        #expect(try saved(store).count == 1)
        #expect(opened == 0)
        maker.openMade { _ in opened += 1 }
        maker.openMade { _ in opened += 1 }
        #expect(opened == 1)
    }
}
