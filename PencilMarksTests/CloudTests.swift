// What keeping puzzles in iCloud needs: a stored shape CloudKit takes, an open
// puzzle that takes changes from another device, and a policy that says so.
// `OtherVersionTests` has the changes that can't be read; `CloudStateTests` what Options says.

import CoreData
import Foundation
import SwiftData
import Testing
@testable import PencilMarks

@MainActor
struct CloudTests {
    /// CloudKit refuses a store with a field that is neither optional nor has a default, or that is unique.
    @Test func everyStoredFieldCanBeKeptInICloud() throws {
        let model = try #require(NSManagedObjectModel.makeManagedObjectModel(for: [
            PuzzleRecord.self, SeriesRecord.self, FolderRecord.self, TagRecord.self, SeriesPhotoRecord.self,
        ]))
        #expect(model.entities.count == PuzzleStore.schema.entities.count, "every record type is checked")
        for entity in model.entities {
            #expect(entity.uniquenessConstraints.isEmpty, "\(entity.name ?? "")")
            for (name, attribute) in entity.attributesByName {
                #expect(attribute.isOptional || attribute.defaultValue != nil, "\(entity.name ?? "").\(name)")
            }
            #expect(entity.relationshipsByName.values.allSatisfy { $0.isOptional && $0.inverseRelationship != nil })
        }
    }

    /// The other device has a context of its own, as iCloud's arriving changes
    /// do. Everything the session holds is compared with the puzzle opened
    /// afresh, so a field left out of the copy fails here.
    @Test(arguments: SessionChange.allCases)
    func anOpenPuzzleTakesEveryChangeFromAnotherDevice(change: SessionChange) async throws {
        let container = try PuzzleStore.makeContainer(inMemory: true)
        let record = try PuzzleStore(context: container.mainContext).addSamplePuzzle()
        let here = try GridPuzzleSession(record: record, context: container.mainContext)
        here.setMark(.yes, at: TestGrid.cell(0, 0, 1, 0))
        here.setMark(.no, at: TestGrid.cell(0, 3, 1, 3))
        here.undo()
        here.setClueState(.done, id: here.clues[0].id)
        here.setFinished(true)
        here.open(here.definition.blocks[1])
        let own = SessionFields.all(of: here)
        here.takeChangesFromOtherDevices()
        #expect(SessionFields.all(of: here) == own, "its own change is no news")

        let other = OtherDevice(container)
        let there = try other.session(record.id)
        change.apply(to: there)
        let (written, place) = (there.record.updatedAt, there.record.placeData)
        try await other.arrive(at: record) { $0.updatedAt == written && $0.placeData == place }
        let stayed = here.place
        here.takeChangesFromOtherDevices()

        let afresh = try GridPuzzleSession(record: record, context: container.mainContext)
        // Where the person is, what the status row says and the count of checks are this screen's own.
        #expect(SessionFields.differing(here, afresh).subtracting(["_place", "_status", "checkRun"]) == [], "\(change)")
        #expect(here.place == stayed.fitted(to: here.definition, clues: here.clues), "the person stays where they are")
        #expect(here.lock == nil && here.saveError == nil)

        here.setClueNote("noted here", id: try #require(here.clues.last).id)
        let kept = try OtherDevice(container).session(record.id)
        let lost = SessionFields.differing(kept, there).intersection(["_definition", "_title", "_work", "_help", "_notes", "_isFinished", "_evaluation"])
        #expect(lost == [], "a later change here keeps the other device's work")
        #expect(kept.clues.map(\.text) == there.clues.map(\.text) && kept.clues.last?.note == "noted here")
    }

    /// iCloud merges a record field by field, so the marks made there can come
    /// with the date of a note typed here. They are noticed all the same.
    @Test func marksThatArriveWithoutANewDateAreNotWrittenOver() async throws {
        let container = try PuzzleStore.makeContainer(inMemory: true)
        let record = try PuzzleStore(context: container.mainContext).addSamplePuzzle()
        let here = try GridPuzzleSession(record: record, context: container.mainContext)
        here.setNotes("typed here")
        let date = record.updatedAt

        let other = OtherDevice(container), there = try other.session(record.id)
        there.setMark(.yes, at: TestGrid.cell(0, 0, 1, 0))
        there.record.updatedAt = date
        try other.context.save()
        let work = there.record.workData
        try await other.arrive(at: record) { $0.workData == work }
        #expect(record.updatedAt == date)

        here.setMark(.no, at: TestGrid.cell(0, 1, 1, 1))
        let kept = try OtherDevice(container).session(record.id)
        #expect(kept.work.mark(at: TestGrid.cell(0, 0, 1, 0)) == .yes, "the other device's mark is still there")
        #expect(kept.work.mark(at: TestGrid.cell(0, 1, 1, 1)) == .no && kept.notes == "typed here")
    }

    /// A tap can come before the screen has heard of the other device's change:
    /// the change is taken in first, and an edit of a clue that is gone does nothing.
    @Test func aChangeFromAnotherDeviceIsTakenInBeforeAnEditHere() async throws {
        let container = try PuzzleStore.makeContainer(inMemory: true)
        let record = try PuzzleStore(context: container.mainContext).addSamplePuzzle()
        let here = try GridPuzzleSession(record: record, context: container.mainContext)
        let last = here.clues.count - 1, gone = try #require(here.clues.last).id
        #expect(last > 0)

        let other = OtherDevice(container)
        let there = try other.session(record.id)
        for clue in there.clues.dropFirst() { there.deleteClue(id: clue.id) }
        there.setNotes("from there")
        try await other.arrive(at: record) { $0.notes == "from there" }

        here.setClueText("edited here", id: gone)
        #expect(here.clues.count == 1 && here.notes == "from there")
        here.moveClues(fromOffsets: [last], toOffset: 0)
        here.setClueNote("kept", id: here.clues[0].id)
        let saved = try OtherDevice(container).session(record.id)
        #expect(saved.notes == "from there" && saved.clues.map(\.note) == ["kept"])
    }

    @Test func thePolicyComesWithTheAppAndNamesICloud() throws {
        let policy = try #require(PolicyText.bundled())
        #expect(policy.title == "Pencil Marks Privacy Policy")
        #expect(policy.blocks.contains(.heading("iCloud")))
        #expect(policy.blocks.contains(.heading("Contact")))
    }

    @Test func thePolicyLinksToThePublishedCopy() {
        #expect(PolicyText.webAddress.absoluteString
            == "https://github.com/jporeda/privacy-policies/blob/main/Pencil-Marks-Privacy.md")
    }

    @Test func thePolicySaysWherePhotosOfASeriesAreKept() throws {
        let policy = try #require(PolicyText.bundled())
        let about = "They stay on your device, in your own iCloud account if you use it, and in backups of your device, until you delete them or the series."
        let found = policy.blocks.contains { block in
            if case .paragraph(let text) = block { text.contains(about) } else { false }
        }
        #expect(found, "the policy is changed with the feature that keeps photos")
    }

    @Test func thePolicySaysWhatWaitsOnTheDeviceWhileAPuzzleIsPhotographed() throws {
        let policy = try #require(PolicyText.bundled())
        let about = "It does not keep the picture of the page. When you photograph a puzzle step by step, a photo you have taken waits on your device until the app has read it, and is deleted then. A small picture of a word the app couldn't read is kept until you have checked that page. These are not put in iCloud or in backups."
        let found = policy.blocks.contains { block in
            if case .paragraph(let text) = block { text.hasSuffix(about) } else { false }
        }
        #expect(found, "the policy is changed with the feature that keeps a photo for a while")
    }

    @Test func wrappedLinesOfThePolicyAreJoined() {
        let text = PolicyText(markdown: "# Title\n\nOne\ntwo.\n\n## Part\n- a\n  b\n- c\n")
        #expect(text.title == "Title")
        #expect(text.blocks == [.paragraph("One two."), .heading("Part"), .bullet("a b"), .bullet("c")])
    }
}
