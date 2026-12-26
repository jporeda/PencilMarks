// Tests how the library splits and orders puzzles, names their series,
// and its sample and delete actions.

import Foundation
import SwiftData
import Testing
@testable import PencilMarks

@MainActor
struct LibraryTests {
    private func entry(_ title: String, _ time: TimeInterval, finished: Bool = false) -> LibraryEntry {
        LibraryEntry(id: UUID(), title: title, summary: "", updatedAt: Date(timeIntervalSince1970: time),
                     isFinished: finished)
    }

    @Test func splitsByFinishedWithNewestFirst() {
        let sections = LibrarySections([
            entry("old", 1), entry("done old", 2, finished: true), entry("new", 3),
            entry("done new", 4, finished: true)
        ])
        #expect(sections.inProgress.map(\.title) == ["new", "old"])
        #expect(sections.finished.map(\.title) == ["done new", "done old"])
    }

    @Test func equalTimesKeepOneOrder() {
        let a = entry("a", 1), b = entry("b", 1)
        #expect(LibrarySections([b, a]) == LibrarySections([a, b]))
    }

    @Test func aPuzzleShowsTheNameOfItsSeries() {
        let manor = UUID(), gone = UUID()
        let names = LibrarySeriesNames([(manor, "Manor Mysteries")])
        #expect(names.name(for: manor) == "Manor Mysteries")
        #expect(names.name(for: nil) == nil)
        #expect(names.name(for: gone) == nil, "a series that was deleted shows no name")
    }

    @Test func twoSeriesWithOneIDDoNotCrashTheLibrary() {
        let id = UUID()
        #expect(LibrarySeriesNames([(id, "First"), (id, "Second")]).name(for: id) == "First")
    }

    @Test func emptyLibraryHasEmptySections() {
        #expect(LibrarySections([]).inProgress.isEmpty)
        #expect(LibrarySections([]).finished.isEmpty)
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
