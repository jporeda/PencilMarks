// Tests how a list of puzzles is split and ordered, and adding the sample
// and deleting it.

import Foundation
import SwiftData
import Testing
@testable import PencilMarks

@MainActor
struct LibraryTests {
    private func entry(_ title: String, _ time: TimeInterval, finished: Bool = false) -> PuzzleEntry {
        PuzzleEntry(id: UUID(), title: title, summary: "", updatedAt: Date(timeIntervalSince1970: time),
                     isFinished: finished)
    }

    @Test func splitsByFinishedWithNewestFirst() {
        let sections = PuzzleSections([
            entry("old", 1), entry("done old", 2, finished: true), entry("new", 3),
            entry("done new", 4, finished: true)
        ])
        #expect(sections.inProgress.map(\.title) == ["new", "old"])
        #expect(sections.finished.map(\.title) == ["done new", "done old"])
    }

    @Test func equalTimesKeepOneOrder() {
        let a = entry("a", 1), b = entry("b", 1)
        #expect(PuzzleSections([b, a]) == PuzzleSections([a, b]))
    }

    @Test func emptyLibraryHasEmptySections() {
        #expect(PuzzleSections([]).inProgress.isEmpty)
        #expect(PuzzleSections([]).finished.isEmpty)
    }

    @Test func sampleCanBeAddedAndDeleted() throws {
        let container = try PuzzleStore.makeContainer(inMemory: true)
        let store = PuzzleStore(context: container.mainContext)
        let record = try store.addSamplePuzzle()
        #expect(try container.mainContext.fetchCount(FetchDescriptor<PuzzleRecord>()) == 1)
        try store.delete(record)
        #expect(try container.mainContext.fetchCount(FetchDescriptor<PuzzleRecord>()) == 0)
    }
}
