// Tests adding the sample puzzle and deleting it.

import Foundation
import SwiftData
import Testing
@testable import PencilMarks

@MainActor
struct LibraryTests {
    @Test func sampleCanBeAddedAndDeleted() throws {
        let container = try PuzzleStore.makeContainer(inMemory: true)
        let store = PuzzleStore(context: container.mainContext)
        let record = try store.addSamplePuzzle()
        #expect(try container.mainContext.fetchCount(FetchDescriptor<PuzzleRecord>()) == 1)
        try store.delete(record)
        #expect(try container.mainContext.fetchCount(FetchDescriptor<PuzzleRecord>()) == 0)
    }
}
