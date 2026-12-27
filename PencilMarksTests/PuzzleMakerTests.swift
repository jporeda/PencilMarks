// Tests saving a made puzzle, and the run behind the sheets that make
// one: once only, cancel, failure and a level that was not reached.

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

    private let easy: PuzzleMaker.Generate = {
        try PuzzleGenerator.generate(MakePuzzleForm().request(seed: 1))
    }

    @Test func twoMakesOfOneTitleGetDifferentTitles() throws {
        let (container, store) = try makeStore()
        defer { withExtendedLifetime(container) {} }
        let first = try store.createMadePuzzle(from: easy())
        let second = try store.createMadePuzzle(from: easy())
        #expect(second.title == "\(first.title) 2")
        #expect(try saved(store).count == 2)
    }

    @Test func aSecondTapMakesOnePuzzleAndOpensIt() async throws {
        let (container, store) = try makeStore()
        defer { withExtendedLifetime(container) {} }
        let maker = PuzzleMaker()
        var opened: [String] = []
        let save: (GeneratedPuzzle) throws -> PuzzleRecord = { try store.createMadePuzzle(from: $0) }
        let run = maker.make(easy, save: save) { opened.append($0.title) }
        #expect(maker.phase == .making)
        #expect(maker.make(easy, save: save) { opened.append($0.title) } == nil)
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
        let run = maker.make(easy, save: { try store.createMadePuzzle(from: $0) }, open: { _ in opened += 1 })
        maker.cancel()
        await run?.value
        #expect(try saved(store).isEmpty)
        #expect(opened == 0)
    }

    @Test func aFailedSaveSaysWhyAndCanBeTriedAgain() async throws {
        let maker = PuzzleMaker()
        let run = maker.make(easy, save: { _ in throw PuzzleStoreError(message: "No room.") }, open: { _ in })
        await run?.value
        #expect(maker.failure == "No room.")
        #expect(maker.phase == .choosing)
    }

    @Test func aPuzzleOfAnotherLevelStillOpens() async throws {
        let (container, store) = try makeStore()
        defer { withExtendedLifetime(container) {} }
        let made = try PuzzleGenerator.generate(MakePuzzleForm().request(seed: 1))
        let other: PuzzleMaker.Generate = {
            GeneratedPuzzle(draft: made.draft, clues: made.clues, grade: made.grade,
                            matchesRequest: false, attempts: 1, themeID: made.themeID)
        }
        let maker = PuzzleMaker()
        var opened = 0
        let run = maker.make(other, save: { try store.createMadePuzzle(from: $0) }, open: { _ in opened += 1 })
        await run?.value
        #expect(maker.phase == .opened)
        #expect(try saved(store).count == 1)
        #expect(opened == 1)
    }
}
