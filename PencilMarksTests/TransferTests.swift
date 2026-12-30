// Tests exporting to CSV files and importing them again.

import Foundation
import SwiftData
import Testing
@testable import PencilMarks

struct CSVTextTests {
    @Test func whatIsWrittenIsReadBack() {
        let table = [["a,b", "say \"hi\"", " spaced "], ["two\r\nlines", "", "Zoë;x"], ["=1", "plain", "\n"]]
        let rows = CSVText.rows(in: CSVText.text(of: CSVText.data(table)) ?? "")
        #expect(rows.map(\.cells) == table)
    }

    @Test func otherSpreadsheetsFilesAreRead() {
        #expect(CSVText.rows(in: "A;B\nx,1;2").map(\.cells) == [["A", "B"], ["x,1", "2"]])
        #expect(CSVText.rows(in: "A\tB\r1\t2").map(\.cells) == [["A", "B"], ["1", "2"]])
        #expect(CSVText.rows(in: "A,B\n\n,\n1,2\n").map(\.number) == [1, 4], "blank rows count, but are left out")
        #expect(CSVText.text(of: Data([0x5A, 0x6F, 0xEB])) == "Zoë", "Excel's older encoding")
        #expect(CSVText.text(of: "Zoë".data(using: .utf16) ?? Data()) == "Zoë")
        #expect(CSVText.rows(in: "").isEmpty)
    }
}

/// Through two real stores: one to export from, one to import into.
@MainActor
struct TransferTests {
    private let container: ModelContainer
    private let other: ModelContainer
    private var store: PuzzleStore { PuzzleStore(context: container.mainContext) }
    private var otherStore: PuzzleStore { PuzzleStore(context: other.mainContext) }

    init() throws {
        container = try PuzzleStore.makeContainer(inMemory: true)
        other = try PuzzleStore.makeContainer(inMemory: true)
    }

    private func manor() throws -> SeriesRecord {
        var people = SeriesList(name: "People", items: ["Ada", "Ben"])
        let color = try people.addProperty("Eye color")
        try people.addProperty("Age")
        try people.setValue("Brown, dark", of: color.id, for: "Ada")
        var rooms = SeriesList(name: "Rooms", items: ["Hall"])
        let floor = try rooms.addProperty("Floor")
        try rooms.setValue("1", of: floor.id, for: "Hall")
        return try store.createSeries(named: "Manor", lists: [people, rooms, SeriesList(name: "Empty")])
    }

    private func file(_ text: String, _ name: String = "Manor.csv") -> TransferFile { TransferFile(name: name, data: Data(text.utf8)) }

    /// A series as its table, which leaves out ids and icons.
    private func table(_ record: SeriesRecord?) throws -> [[String]] { SeriesCSV.table(of: try #require(record).series()) }

    @Test func aSeriesComesBackWhole() async throws {
        let record = try manor()
        let files = try await store.export(.series(record.id))
        #expect(files.map(\.name) == ["Manor.csv"])
        let plan = try await otherStore.plan(for: files)
        #expect(plan.lines == [.init(title: "Manor", detail: "New series: 3 new categories, 3 new items, 3 new properties, 2 values filled in")])
        #expect(try otherStore.allSeries().isEmpty, "a plan saves nothing")
        try otherStore.save(plan)
        #expect(try table(otherStore.allSeries().first) == table(record))
        let again = try await otherStore.plan(for: files)
        #expect(!again.changesAnything && again.lines[0].detail == "Nothing new")
    }

    @Test func theFileWinsAndEmptyCellsChangeNothing() async throws {
        let record = try manor()
        let plan = try await store.plan(for: [file("Series,Category,Item,Eye color,Age\r\nmanor,PEOPLE,ada,Green,34\r\nManor,People,Ben,,\r\nManor,People,Cy,Blue,\r\n")])
        #expect(plan.lines[0].detail == "1 new item, 2 values filled in, 1 value replaced")
        try store.save(plan)
        let people = try #require(try record.series().list(named: "People"))
        #expect(people.items == ["Ada", "Ben", "Cy"])
        #expect(people.properties.map { people.value(of: $0.id, for: "Ada") } == ["Green", "34"])
        #expect(try record.series().lists.count == 3, "nothing is deleted")
        try store.save(try await store.plan(for: [file("Category,Item,Eye color\nPeople,Ada,\n")]))
        #expect(try record.series().list(named: "People")?.filledCount(for: "Ada") == 2, "named by its file, with an empty cell")
    }

    /// Something added to a series while the import sheet is open, such as by another device.
    @Test func whatWasAddedSinceTheFileWasReadStays() async throws {
        let record = try manor()
        let plan = try await store.plan(for: [file("Category,Item,Age\nPeople,Cy,50\n")])
        var series = try record.series()
        try series.editList(series.lists[0].id) { try $0.addItem("Dot") }
        try series.addList(named: "Pets")
        try series.rename(to: "Old Manor")
        try store.updateSeries(record, to: series)

        try store.save(plan)
        let after = try record.series()
        #expect(after.lists[0].items == ["Ada", "Ben", "Dot", "Cy"])
        #expect(after.lists.map(\.name) == ["People", "Rooms", "Empty", "Pets"])
        #expect(try store.allSeries().map(\.title) == ["Old Manor"], "found by what it is, not its name")
    }

    @Test func aSeriesThatCantBeReadStopsOnlyItsOwnImport() async throws {
        let damaged = try store.createSeries(named: "Attic")
        damaged.listsData = Data("not lists".utf8)
        try container.mainContext.save()
        let record = try manor()
        try store.save(try await store.plan(for: [file("Category,Item\nPeople,Cy\n")]))
        #expect(try record.series().lists[0].items == ["Ada", "Ben", "Cy"])
        #expect(damaged.listsData == Data("not lists".utf8), "it is left as it is")

        await #expect { try await store.plan(for: [file("Category,Item\nPeople,Cy\n", "Attic.csv")]) } throws: {
            $0.localizedDescription == "The app can't read what is saved in Attic, so nothing can be added to it."
        }
    }

    @Test func puzzlesComeBackWithTheirCluesMarksAndNotes() async throws {
        let series = try store.createSeries(named: "Manor")
        let draft = PuzzleDraft(title: "Dinner, late", categories: Manor.definition.categories, clueTexts: Manor.clues.map(\.text))
        let record = try store.createGridPuzzle(from: draft, in: series, made: Manor.clues.map(\.clue))
        let session = try GridPuzzleSession(record: record, context: container.mainContext)
        session.changeWork { $0 = GridWork(marks: Manor.marks(Manor.stuck)) }
        session.setClueState(.done, id: session.clues[0].id)
        session.setClueState(.partlyDone, id: session.clues[1].id)
        session.setNotes("First line\nSecond, line")
        session.setHelp(HelpSettings(flagMistakes: true))
        session.setFinished(true)
        let files = try await store.export(.series(series.id))
        #expect(files.map(\.name) == ["Manor.csv", "Manor Puzzles.csv"])
        try otherStore.save(try await otherStore.plan(for: files))

        let copy = try #require(try other.mainContext.fetch(FetchDescriptor<PuzzleRecord>()).first)
        let opened = try GridPuzzleSession(record: copy, context: other.mainContext)
        #expect(copy.title == "Dinner, late" && copy.isFinished && copy.notes == "First line\nSecond, line")
        #expect(try otherStore.series(for: copy)?.title == "Manor")
        #expect(opened.work.marks == session.work.marks && !opened.work.canUndo && opened.help == session.help)
        #expect(opened.clues.map(\.text) == session.clues.map(\.text) && opened.clues.map(\.state) == session.clues.map(\.state))
        #expect(opened.made?.map(\.clue) == Manor.clues.map(\.clue))
        #expect(CheckBlocker.blocker(made: opened.made, clues: opened.clues, definition: opened.definition) == nil, "it can be checked")

        let again = try await otherStore.plan(for: files)
        #expect(!again.changesAnything && again.lines.last?.detail == "1 already here, left as it is")
        #expect(try table(otherStore.allSeries().first) == table(series))
    }

    @Test func randomPuzzlesAreTheOnesInNoSeries() async throws {
        _ = try store.addSamplePuzzle()
        _ = try store.createGridPuzzle(from: SamplePuzzle.draft, in: try store.createSeries(named: "Manor"))
        let files = try await store.export(.randomPuzzles)
        #expect(files.map(\.name) == ["Random Puzzles.csv"])
        let plan = try await otherStore.plan(for: files)
        #expect(plan.lines == [.init(title: "Puzzles", detail: "1 new")])
        try otherStore.save(plan)
        #expect(try otherStore.loosePuzzles().count == 1 && otherStore.allSeries().isEmpty)
    }

    @Test(arguments: [
        ("Name,Color\nAda,Blue", "Manor.csv: The first row needs the columns Category and Item, or those of a puzzle export."),
        ("", "Manor.csv: The file is empty."),
        ("Category,Item\n,Ada", "Manor.csv: row 2: The category is missing."),
        ("Series,Number,Puzzle,Part\n,1,Tea,Category,A,x,y,z", "Manor.csv: row 2: “Tea” needs 3 to 6 categories."),
        ("Series,Number,Puzzle,Part\n,1,Tea,Tree,A", "Manor.csv: row 2: “Tree” is not a part of a puzzle.")
    ])
    func aFileThatCantBeUsedSaysWhere(text: String, problem: String) async throws {
        await #expect { try await store.plan(for: [file(text)]) } throws: { $0.localizedDescription == problem }
    }

    @Test func aMarkOutsideThePuzzleIsRefused() async throws {
        let rows = ["A,a1,a2,a3", "B,b1,b2,b3", "C,c1,c2,c3"].map { ",1,Tea,Category,\($0)" } + [",1,Tea,Match,A,a1,B,zz"]
        let text = "Series,Number,Puzzle,Part\n" + rows.joined(separator: "\n")
        await #expect { try await store.plan(for: [file(text)]) } throws: { $0.localizedDescription == "Manor.csv: row 5: “a1” and “zz” are not a square of “Tea”." }
    }
}
