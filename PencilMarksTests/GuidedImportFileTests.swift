// Tests the file an unfinished photo puzzle is kept in: what comes back, files
// that can't be read, photos, backups, and series that are gone.

import Foundation
import Testing
@testable import PencilMarks

struct GuidedImportFileTests {
    private let root = FileManager.default.temporaryDirectory.appendingPathComponent("guided-files-\(UUID().uuidString)")
    private let series = UUID()

    private func file() -> GuidedImportFile { GuidedImportFile(seriesID: series, in: root) }
    private var workFile: URL { root.appendingPathComponent(series.uuidString).appendingPathComponent("work.json") }
    private var waiting: URL { root.appendingPathComponent(series.uuidString).appendingPathComponent("Waiting") }

    /// A puzzle in the middle of everything: categories in it and being checked, a question
    /// with its picture, an item left out, a choice made, clues, a photo and a page that wait.
    private func busy() throws -> GuidedImport {
        var work = Guided.ready()
        work.folderID = UUID()
        var found = Guided.read("Cakes", ["Lemon", "Plum", "Cherry", "Ginger", "Walnut"], hair: ["Tart", "", "", "", ""], drawing: Data([7, 7]))
        found.questions = [.init(subject: .item(found.items[1].id), printed: "P1um", picture: Data([9, 8, 7])),
                           .init(subject: .column(found.columns[0].id))]
        let id = Guided.check(found, in: &work)
        let cakes = try #require(work.category(id))
        var saved = SeriesList(name: "Cakes", items: ["Lemmon"])
        let hair = try saved.addProperty("Hair")
        try saved.setValue("Sour", of: hair.id, for: "Lemmon")
        guard case .name(let name, _) = cakes.differences(from: saved)[0].kind else { throw CocoaError(.coderInvalidValue) }
        work.edit(id) {
            $0.leaveOut(Guided.id(of: "Walnut", in: cakes))
            $0.choose(.change, for: name)
            $0.answered = 1
        }
        work.waiting = [GuidedPhoto(purpose: .rest(of: id), isAlone: false), GuidedPhoto(purpose: .cluesAgain)]
        _ = work.take(GuidedRead(text: "1. Ada was in the Attic today.\n2. Ben never had the Rope."), for: GuidedPhoto(purpose: .category), lists: [])
        work.place = .editItem(id, Guided.id(of: "Plum", in: cakes))
        work.typed = ["name": "Plu"]
        return work
    }

    @Test func whatIsKeptComesBackTheSameInEveryState() throws {
        defer { try? FileManager.default.removeItem(at: root) }
        let busy = try busy()
        var states = [GuidedImport(), GuidedImport(folderID: UUID()), Guided.ready(), busy]
        let places: [GuidedPlace] = [.puzzle, .question(UUID()), .category(UUID()), .differences(UUID()), .clues, .editClue(3), .cluesText,
                                     .saved, .unknownPage(UUID())]
        states += places.map { place in
            var work = busy
            work.place = place
            return work
        }
        for (number, work) in states.enumerated() {
            try file().startOver(number: 0)
            let writer = file()
            #expect(writer.load() == .none)
            try writer.save(work, number: number + 1)
            #expect(file().load() == .work(work))
        }
    }

    /// If this fails, a change to the puzzle's stored shape lost what people had unfinished: raise
    /// `GuidedImportFile.version` and read the old shape too.
    @Test func aFileWrittenByVersionOneIsStillRead() throws {
        defer { try? FileManager.default.removeItem(at: root) }
        try FileManager.default.createDirectory(at: workFile.deletingLastPathComponent(), withIntermediateDirectories: true)
        try Data(GuidedFileFixture.version1.utf8).write(to: workFile)
        guard case .work(let work) = file().load() else {
            Issue.record("version 1 can't be read any more")
            return
        }
        #expect(work.name == "Supper" && work.isNameTyped)
        #expect(work.inPuzzle.map(\.name) == ["People", "Places", "Things"])
        #expect(work.itemCount == 4)
        let cakes = try #require(work.checking.first)
        #expect(cakes.tickedNames == ["Lemon", "Plum", "Cherry", "Ginger"])
        #expect(cakes.leftOut.count == 1 && cakes.answered == 1 && cakes.found.questions.count == 2)
        #expect(cakes.found.items[0].drawing == Data([7, 7]))
        #expect(cakes.kept.items.first?.values.values.first == "Tart")
        #expect(work.clues.texts.count == 2 && work.clues.state == .used && work.clues.split == .numbers)
        #expect(work.waiting.map(\.purpose) == [.rest(of: cakes.id), .cluesAgain])
        #expect(work.unknownPages.first?.lineCount == 2)
        #expect(work.typed == ["name": "Plu"])
        guard case .editItem(cakes.id, _) = work.place else {
            Issue.record("Edit Item was open")
            return
        }
    }

    @Test func picturesOfUnclearWordsAreKeptApartAndGoOnceThePageIsChecked() throws {
        defer { try? FileManager.default.removeItem(at: root) }
        var work = try busy()
        let writer = file()
        _ = writer.load()
        try writer.save(work, number: 1)
        let picture = Data([9, 8, 7]).base64EncodedString()
        #expect(!String(decoding: try Data(contentsOf: workFile), as: UTF8.self).contains(picture))
        #expect(String(decoding: try Data(contentsOf: waiting.appendingPathComponent("snippets.json")), as: UTF8.self).contains(picture))

        let id = try #require(work.checking.first).id
        work.edit(id) { $0.dropSnippets() }
        try writer.save(work, number: 2)
        #expect(!FileManager.default.fileExists(atPath: waiting.appendingPathComponent("snippets.json").path))
        #expect(file().load() == .work(work))
    }

    @Test func aDamagedFileIsKeptAndNeverWrittenOver() throws {
        defer { try? FileManager.default.removeItem(at: root) }
        try FileManager.default.createDirectory(at: workFile.deletingLastPathComponent(), withIntermediateDirectories: true)
        let damaged = Data("{ not what was written".utf8)
        try damaged.write(to: workFile)
        let reader = file()
        #expect(reader.load() == .unreadable)
        #expect(throws: GuidedImportFileError.self) { try reader.save(Guided.ready(), number: 1) }
        #expect(throws: GuidedImportFileError.self) { try file().save(Guided.ready(), number: 1) }
        #expect(try Data(contentsOf: workFile) == damaged)

        try reader.startOver(number: 1)
        #expect(!FileManager.default.fileExists(atPath: workFile.path), "Start Over removes it")
        let fresh = Guided.ready()
        try reader.save(fresh, number: 2)
        #expect(file().load() == .work(fresh))
    }

    @Test func aFileOfANewerVersionIsKeptAndNeverWrittenOver() throws {
        defer { try? FileManager.default.removeItem(at: root) }
        let writer = file()
        _ = writer.load()
        try writer.save(Guided.ready(), number: 1)
        let text = String(decoding: try Data(contentsOf: workFile), as: UTF8.self)
        #expect(text.contains("\"version\":\(GuidedImportFile.version)"))
        let newer = Data(text.replacingOccurrences(of: "\"version\":\(GuidedImportFile.version)", with: "\"version\":\(GuidedImportFile.version + 1)").utf8)
        try newer.write(to: workFile)
        let reader = file()
        #expect(reader.load() == .unreadable, "a newer version may mean something else by the same words")
        #expect(throws: GuidedImportFileError.self) { try reader.save(GuidedImport(), number: 5) }
        #expect(try Data(contentsOf: workFile) == newer)
    }

    @Test func anOlderStateNeverReplacesANewerOne() throws {
        defer { try? FileManager.default.removeItem(at: root) }
        let writer = file()
        _ = writer.load()
        var newer = GuidedImport()
        newer.typeName("Newer")
        try writer.save(newer, number: 2)
        try writer.save(GuidedImport(), number: 1)
        #expect(file().load() == .work(newer))
        try writer.startOver(number: 3)
        try writer.save(newer, number: 3)
        #expect(file().load() == .none, "a write from before Start Over doesn't bring the puzzle back")
    }

    @Test func photosWaitOutsideBackupsAndGoWhenRemovedOrStartedOver() throws {
        defer { try? FileManager.default.removeItem(at: root) }
        let file = file()
        let first = UUID(), second = UUID()
        try file.addPhoto(Data([1]), id: first)
        try file.addPhoto(Data([2]), id: second)
        #expect(Set(file.photoIDs()) == [first, second])
        #expect(file.photo(second) == Data([2]))
        #expect(try waiting.resourceValues(forKeys: [.isExcludedFromBackupKey]).isExcludedFromBackup == true)
        #expect(try root.appendingPathComponent(series.uuidString).resourceValues(forKeys: [.isExcludedFromBackupKey]).isExcludedFromBackup != true,
                "the puzzle itself is backed up")

        file.removePhoto(first)
        #expect(file.photoIDs() == [second])
        #expect(file.photo(first) == nil)
        try file.startOver(number: 1)
        #expect(file.photoIDs().isEmpty)
        #expect(!FileManager.default.fileExists(atPath: waiting.path))
    }

    @Test func theUnfinishedPuzzlesOfSeriesThatAreGoneAreRemoved() throws {
        defer { try? FileManager.default.removeItem(at: root) }
        #expect(!GuidedImportFile.hasAny(in: root))
        let gone = UUID()
        let kept = Guided.ready()
        for id in [series, gone] {
            let file = GuidedImportFile(seriesID: id, in: root)
            _ = file.load()
            try file.save(kept, number: 1)
            try file.addPhoto(Data([1]), id: UUID())
        }
        let other = root.appendingPathComponent("Something else")
        try FileManager.default.createDirectory(at: other, withIntermediateDirectories: true)
        #expect(GuidedImportFile.hasAny(in: root))
        GuidedImportFile.removeAll(except: [series], in: root)
        #expect(!FileManager.default.fileExists(atPath: root.appendingPathComponent(gone.uuidString).path))
        #expect(file().load() == .work(kept))
        #expect(file().photoIDs().count == 1)
        #expect(FileManager.default.fileExists(atPath: other.path), "only folders named for a series are touched")
    }
}
