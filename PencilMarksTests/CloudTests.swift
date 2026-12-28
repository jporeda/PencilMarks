// What keeping puzzles in iCloud needs: a stored shape CloudKit takes, an open
// puzzle that takes changes from another device, and a policy that says so.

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
            PuzzleRecord.self, SeriesRecord.self, FolderRecord.self, TagRecord.self,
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

    @Test func anOpenPuzzleTakesChangesFromAnotherDevice() throws {
        let context = ModelContext(try PuzzleStore.makeContainer(inMemory: true))
        let record = try PuzzleStore(context: context).addSamplePuzzle()
        let here = try GridPuzzleSession(record: record, context: context)
        let section = here.definition.blocks[1]
        here.open(section)
        here.setNotes("from here")
        here.takeChangesFromOtherDevices()
        #expect(here.notes == "from here", "its own change is no news")

        let there = try GridPuzzleSession(record: record, context: context, now: { Date().addingTimeInterval(60) })
        there.setNotes("from there")
        there.setFinished(true)
        #expect(here.notes == "from here")
        here.takeChangesFromOtherDevices()
        #expect(here.notes == "from there" && here.isFinished)
        #expect(here.place.section == section, "the person stays where they are")
        here.rename(to: "Renamed")
        #expect(record.notes == "from there", "a later change here keeps the other device's work")
    }

    @Test func thePolicyComesWithTheAppAndNamesICloud() throws {
        let policy = try #require(PolicyText.bundled())
        #expect(policy.title == "Pencil Marks Privacy Policy")
        #expect(policy.blocks.contains(.heading("iCloud")))
        #expect(policy.blocks.contains(.heading("Contact")))
    }

    @Test func wrappedLinesOfThePolicyAreJoined() {
        let text = PolicyText(markdown: "# Title\n\nOne\ntwo.\n\n## Part\n- a\n  b\n- c\n")
        #expect(text.title == "Title")
        #expect(text.blocks == [.paragraph("One two."), .heading("Part"), .bullet("a b"), .bullet("c")])
    }
}
