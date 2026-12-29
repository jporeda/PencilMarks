// Tests the guided photo import under its screens: photos read in turn away
// from the main thread, late readings, Stop, leaving and coming back, Start
// Over and saving.

import Foundation
import SwiftData
import Testing
@testable import PencilMarks

/// Holds readings back until a test lets them go.
private actor Gate {
    private var isOpen = false
    private var waiting: [CheckedContinuation<Void, Never>] = []

    func pass() async {
        if !isOpen { await withCheckedContinuation { waiting.append($0) } }
    }

    func open() {
        isOpen = true
        waiting.forEach { $0.resume() }
        waiting = []
    }
}

@MainActor
struct GuidedImportModelTests {
    private let container: ModelContainer
    private let root = FileManager.default.temporaryDirectory.appendingPathComponent("guided-model-\(UUID().uuidString)")
    private let series: SeriesRecord

    init() throws {
        container = try PuzzleStore.makeContainer(inMemory: true)
        series = try PuzzleStore(context: container.mainContext).createSeries(named: "Manor", lists: [SeriesList(name: "People", items: Guided.people)])
    }

    private var file: GuidedImportFile { GuidedImportFile(seriesID: series.id, in: root) }

    /// A model whose photos are text: the reader gives the picture's bytes back as what was read.
    private func model(gate: Gate? = nil, slow: String? = nil, now: @escaping () -> Date = Date.init) -> GuidedImportModel {
        GuidedImportModel(seriesID: series.id, context: container.mainContext, file: file, reader: { data in
            let text = String(decoding: data, as: UTF8.self)
            #expect(!Thread.isMainThread, "reading is away from the main thread")
            if let gate, slow == nil || text.contains(slow ?? "") { await gate.pass() }
            if text == "broken" { throw ImportReadError.notAPicture }
            return ImportReadResult(text: text)
        }, isKnownWord: { _ in true }, now: now)
    }

    private func photo(_ lines: String...) -> Data { Data(lines.joined(separator: "\n").utf8) }

    private func cleanUp() { try? FileManager.default.removeItem(at: root) }

    // MARK: Reading

    @Test func photosAreReadInTurnAndDeletedOnceRead() async throws {
        defer { cleanUp() }
        let gate = Gate()
        let model = model(gate: gate)
        model.add([photo("Ada", "Ben", "Cy"), photo("Attic", "Garden", "Cellar"), photo("1. Ada was in the Attic today.", "2. Ben was never in the Garden.")],
                  for: .category)
        #expect(model.work.waiting.count == 3)
        #expect(model.reading?.id == model.work.waiting[0].id)
        #expect(file.photoIDs().count == 3, "they are kept until they are read")
        #expect(model.announcement == "Reading the photo")
        #expect(model.blocks.first?.kind == .photosWaiting)

        await gate.open()
        await model.settled()
        #expect(model.work.waiting.isEmpty && model.reading == nil)
        #expect(file.photoIDs().isEmpty, "a photo is deleted once it is read")
        #expect(model.work.checking.map(\.tickedNames) == [["Ada", "Ben", "Cy"], ["Attic", "Garden", "Cellar"]], "in the order they were taken")
        #expect(model.work.clues.texts.count == 2, "numbered lines among them wait for the clue step")
        #expect(model.work.place == .category(model.work.checking[0].id), "the first is opened to be checked")
        #expect(model.nextStep == .check(model.work.checking[0].id))
    }

    @Test func aSlowOlderReadingNeverReplacesANewerOne() async throws {
        defer { cleanUp() }
        let gate = Gate()
        let model = model(gate: gate, slow: "Old")
        model.add([photo("Ada", "Ben", "Cy")], for: .category)
        await model.settled()
        let id = try #require(model.work.checking.first).id

        model.add([photo("Old One", "Old Two", "Old Three")], for: .again(id))
        let old = try #require(model.reading)
        model.add([photo("New One", "New Two", "New Three")], for: .again(id))
        #expect(model.work.waiting.count == 1, "the newer photo takes the older one's place")
        #expect(model.reading?.id != old.id)
        #expect(file.photo(old.id) == nil)
        await model.settled()
        #expect(model.work.category(id)?.tickedNames == ["New One", "New Two", "New Three"])

        await gate.open()
        try await Task.sleep(for: .milliseconds(200))
        await model.settled()
        #expect(model.work.category(id)?.tickedNames == ["New One", "New Two", "New Three"], "the old reading came late and changed nothing")
        #expect(model.work.categories.count == 1)
    }

    @Test func photoAgainKeepsTheOldReadingUntilTheNewOneIsReadAndStopWorksAtOnce() async throws {
        defer { cleanUp() }
        let gate = Gate()
        let model = model(gate: gate, slow: "Later")
        model.add([photo("Ada", "Ben", "Cy")], for: .category)
        await model.settled()
        let id = try #require(model.work.checking.first).id

        model.add([photo("Later One", "Later Two", "Later Three"), photo("Later Four")], for: .again(id))
        #expect(model.work.category(id)?.tickedNames == ["Ada", "Ben", "Cy"], "the old reading stays meanwhile")
        model.stop()
        #expect(model.reading == nil && model.work.waiting.isEmpty && !model.isReading)
        #expect(file.photoIDs().isEmpty, "photos that were not read are deleted too")
        await gate.open()
        try await Task.sleep(for: .milliseconds(200))
        await model.settled()
        #expect(model.work.category(id)?.tickedNames == ["Ada", "Ben", "Cy"])
    }

    @Test func aPhotoWithNoWordsOrThatCantBeReadSaysSoAndIsDeleted() async throws {
        defer { cleanUp() }
        let model = model()
        model.add([photo(" ")], for: .category)
        await model.settled()
        #expect(model.readProblem == .init(purpose: .category, reason: nil))
        #expect(model.work.categories.isEmpty)
        model.add([photo("broken")], for: .clues)
        #expect(model.readProblem == nil, "a new photo clears the old problem")
        await model.settled()
        #expect(model.readProblem == .init(purpose: .clues, reason: ImportReadError.notAPicture.localizedDescription))
        #expect(file.photoIDs().isEmpty)
        #expect(model.work.waiting.isEmpty)
    }

    @Test func aCluePageAloneIsAskedAbout() async throws {
        defer { cleanUp() }
        let model = model()
        model.add([photo("1. Ada was in the Attic today.", "2. Ben was never in the Garden.")], for: .category)
        await model.settled()
        let page = try #require(model.work.unknownPages.first)
        #expect(page.lineCount == 2)
        #expect(model.work.place == .unknownPage(page.id))
    }

    // MARK: Leaving and coming back

    @Test func workAndPhotosSurviveLeavingAndAreReadAfterComingBack() async throws {
        defer { cleanUp() }
        let gate = Gate()
        let first = model(gate: gate)
        first.change { $0.typeName("Supper") }
        first.add([photo("Ada", "Ben", "Cy"), photo("Attic", "Garden", "Cellar")], for: .category)
        first.change { $0.typed = ["name": "Supp"] }
        first.keepNow()
        let left = first.work

        // The app is closed, and opened again later.
        let second = model()
        #expect(second.work == left, "the same puzzle, with what was typed")
        #expect(second.reading != nil)
        await second.settled()
        #expect(second.work.checking.map(\.tickedNames) == [["Ada", "Ben", "Cy"], ["Attic", "Garden", "Cellar"]])
        #expect(file.photoIDs().isEmpty)
        await gate.open()
        await first.settled()
    }

    @Test func everyChangeIsKeptWithoutAsking() async throws {
        defer { cleanUp() }
        let model = model()
        model.change { $0.typeName("Supper") }
        model.change { $0.place = .saved }
        await model.settled()
        #expect(file.load() == .work(model.work))
        #expect(model.fileProblem == nil)
    }

    @Test func aPhotoThatIsGoneAfterARestoreStopsWaiting() async throws {
        defer { cleanUp() }
        let gate = Gate()
        let first = model(gate: gate)
        first.add([photo("Ada", "Ben", "Cy")], for: .category)
        first.keepNow()
        let id = try #require(first.work.waiting.first).id
        file.removePhoto(id)
        try file.addPhoto(Data([1]), id: UUID())
        let second = model()
        #expect(second.work.waiting.isEmpty)
        #expect(file.photoIDs().isEmpty, "a photo nothing waits for is deleted")
        await gate.open()
        await first.settled()
    }

    @Test func whatCantBeReadIsKeptUntilStartOver() async throws {
        defer { cleanUp() }
        let folder = root.appendingPathComponent(series.id.uuidString)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let damaged = Data("damaged".utf8)
        try damaged.write(to: folder.appendingPathComponent("work.json"))
        let model = model()
        #expect(model.status == .unreadable)
        model.change { $0.typeName("Supper") }
        model.add([photo("Ada")], for: .category)
        model.keepNow()
        await model.settled()
        #expect(try Data(contentsOf: folder.appendingPathComponent("work.json")) == damaged, "nothing is removed until Start Over")
        model.tryAgain()
        #expect(model.status == .unreadable)

        model.startOver()
        #expect(model.status == .open)
        #expect(!FileManager.default.fileExists(atPath: folder.path))
        model.change { $0.typeName("Supper") }
        await model.settled()
        #expect(file.load() == .work(model.work))
    }

    // MARK: Start Over and saving

    @Test func startOverLeavesNothingBehindAndTheSeriesAsItWas() async throws {
        defer { cleanUp() }
        let gate = Gate()
        let model = model(gate: gate, slow: "Garden")
        let before = series.listsData
        let folder = UUID()
        model.change { $0 = Guided.ready(); $0.folderID = folder }
        model.add([photo("Attic", "Garden", "Cellar")], for: .category)
        await Task.yield()
        model.startOver()
        await gate.open()
        try await Task.sleep(for: .milliseconds(200))
        await model.settled()
        #expect(model.work == GuidedImport(folderID: folder), "only the folder stays")
        #expect(!FileManager.default.fileExists(atPath: root.appendingPathComponent(series.id.uuidString).path))
        #expect(series.listsData == before)
        #expect(try PuzzleStore(context: container.mainContext).puzzles(in: series).isEmpty)
    }

    @Test func savingRemovesTheUnfinishedPuzzleAndStartsANewOneInTheSameFolder() async throws {
        defer { cleanUp() }
        let store = PuzzleStore(context: container.mainContext)
        let folder = try store.makeFolder(named: "One", in: series.id).id
        let model = model()
        model.change { $0 = Guided.ready(); $0.folderID = folder }
        await model.settled()
        #expect(model.blocks.isEmpty)
        guard case .saved(let puzzle) = model.save() else {
            Issue.record("the puzzle should have been saved")
            return
        }
        #expect(puzzle.folderID == folder)
        #expect(model.work == GuidedImport(folderID: folder), "nothing else is carried over")
        #expect(model.savedTitle == "Supper")
        #expect(model.savedMessage == "Supper was saved in One. This is a new puzzle.")
        #expect(GuidedDock.make(for: .puzzle, model.facts(cameraOff: nil)).message == model.savedMessage, "the new page says what happened to the last one")
        #expect(model.lastPuzzle?.title == "Supper")
        #expect(model.lastPuzzle?.buttonTitle(for: model.work) == "Use All 3")
        await model.settled()
        #expect(file.load() == .none)
        #expect(try store.puzzles(in: series).count == 1)
    }

    @Test func aSaveThatNeedsAChoiceOpensTheDifferencesAndSavesNothing() async throws {
        defer { cleanUp() }
        let store = PuzzleStore(context: container.mainContext)
        let model = model()
        var unnamed = Guided.ready()
        unnamed.typeName("")
        model.change { $0 = unnamed }
        guard case .failed(let message) = model.save() else {
            Issue.record("it can't be saved without a name")
            return
        }
        #expect(message == "Type a name for the puzzle to save it.")

        model.change { $0 = Guided.ready() }
        var changed = try series.series()
        try changed.editList(changed.lists[0].id) { try $0.changeItem(at: 0, to: "Adda") }
        try store.updateSeries(series, to: changed)
        guard case .needsChoices = model.save() else {
            Issue.record("a choice is needed first")
            return
        }
        #expect(model.work.place == .differences(model.work.inPuzzle[0].id))
        #expect(model.lists[0].items.first == "Adda", "the differences are with the series as it is now")
        #expect(try store.puzzles(in: series).isEmpty)
        #expect(model.work.inPuzzle.count == 3, "the unfinished puzzle stays")
    }

    @Test func theSecondTapOfADoubleTapOnUseAllTakesNothingOut() throws {
        defer { cleanUp() }
        var time = Date(timeIntervalSince1970: 0)
        let model = model(now: { time })
        let people = try #require(model.lists.first)
        model.toggleUse(of: people)
        #expect(model.work.inPuzzle.map(\.name) == ["People"])
        #expect(model.announcement == "People added")
        time += 0.2
        model.toggleUse(of: people)
        #expect(model.work.inPuzzle.count == 1, "one tap of a double tap does one thing")
        time += 1
        model.toggleUse(of: people)
        #expect(model.work.inPuzzle.isEmpty, "Take Out, tapped on purpose")
    }

    // MARK: Series that are gone, and one model for each series

    @Test func aSeriesHasOneModelWhileItsPhotosAreRead() async throws {
        defer { cleanUp() }
        let gate = Gate()
        let models = GuidedImportModels(root: root, reader: { data in
            await gate.pass()
            return ImportReadResult(text: String(decoding: data, as: UTF8.self))
        })
        let first = models.model(forSeries: series.id, folderID: nil, context: container.mainContext)
        #expect(models.model(forSeries: series.id, folderID: nil, context: container.mainContext) === first)
        first.change { $0.typeName("Supper") }
        first.add([photo("Ada", "Ben", "Cy")], for: .category)
        models.closed(forSeries: series.id)
        #expect(file.load() == .work(first.work), "closing writes what was done")
        #expect(models.model(forSeries: series.id, folderID: nil, context: container.mainContext) === first, "it still reads, so it is the same one")

        await gate.open()
        await first.settled()
        #expect(models.model(forSeries: series.id, folderID: nil, context: container.mainContext) === first, "opened again, it stays when the reading ends")

        first.add([photo("Attic", "Garden", "Cellar")], for: .category)
        models.closed(forSeries: series.id)
        await first.settled()
        let later = models.model(forSeries: series.id, folderID: nil, context: container.mainContext)
        #expect(later !== first)
        #expect(later.work.checking.map(\.tickedNames) == [["Ada", "Ben", "Cy"], ["Attic", "Garden", "Cellar"]], "what was read after closing was kept")
    }

    @Test func theRowThatContinuesSeesWhatTheOpenModelHasAndWhatTheFileHas() async throws {
        defer { cleanUp() }
        let models = GuidedImportModels(root: root, reader: { ImportReadResult(text: String(decoding: $0, as: UTF8.self)) })
        #expect(models.unfinished(forSeries: series.id) == .none)
        #expect(PhotosRow(models.unfinished(forSeries: series.id)).title == "Photograph Step by Step")

        let model = models.model(forSeries: series.id, folderID: nil, context: container.mainContext)
        #expect(PhotosRow(models.unfinished(forSeries: series.id)).title == "Photograph Step by Step", "opened and left untouched, there is nothing to continue")
        model.change { $0 = Guided.ready() }
        // The change may not be in the file yet; the row must not miss it.
        var row = PhotosRow(models.unfinished(forSeries: series.id))
        #expect(row.title == "Continue with Photos" && row.detail == "3 categories done. Nothing was lost.")

        models.closed(forSeries: series.id)
        await model.settled()
        row = PhotosRow(models.unfinished(forSeries: series.id))
        #expect(row.title == "Continue with Photos" && row.detail == "3 categories done. Nothing was lost.", "and from the file once the model is gone")

        try Data("not json".utf8).write(to: file.folder.appending(path: "work.json"))
        row = PhotosRow(models.unfinished(forSeries: series.id))
        #expect(row.title == "Continue with Photos" && row.detail == "What was kept can't be opened. Tap to see what can be done.")
    }

    /// From New Puzzle, where the import itself is not open.
    @Test func newPuzzleCanStartOverAlsoWhatCannotBeRead() async throws {
        defer { cleanUp() }
        let models = GuidedImportModels(root: root, reader: { ImportReadResult(text: String(decoding: $0, as: UTF8.self)) })
        #expect(PhotosRow(models.unfinished(forSeries: series.id)).unfinished == nil, "nothing to start over")
        let model = models.model(forSeries: series.id, folderID: nil, context: container.mainContext)
        model.change { $0 = Guided.ready() }
        models.closed(forSeries: series.id)
        await model.settled()
        let unfinished = try #require(PhotosRow(models.unfinished(forSeries: series.id)).unfinished)
        #expect(unfinished.startOverMessage(series: "Manor").hasSuffix(" are thrown away. Nothing has been added to Manor yet, so Manor stays as it was."))

        for isDamaged in [false, true] {
            if isDamaged {
                try FileManager.default.createDirectory(at: file.folder, withIntermediateDirectories: true)
                try Data("not json".utf8).write(to: file.folder.appending(path: "work.json"))
                #expect(PhotosRow(models.unfinished(forSeries: series.id)).unfinished == GuidedImport())
            }
            models.startOver(forSeries: series.id, context: container.mainContext)
            #expect(models.model(forSeries: series.id, folderID: nil, context: container.mainContext).work.isUntouched)
            models.closed(forSeries: series.id)
            #expect(PhotosRow(models.unfinished(forSeries: series.id)).unfinished == nil, "gone for good")
        }
    }

    @Test func everythingOpenIsWrittenWhenTheAppGoesToTheBackground() async throws {
        defer { cleanUp() }
        let gate = Gate()
        let models = GuidedImportModels(root: root, reader: { data in
            await gate.pass()
            return ImportReadResult(text: String(decoding: data, as: UTF8.self))
        })
        let model = models.model(forSeries: series.id, folderID: nil, context: container.mainContext)
        await model.settled()
        model.change { $0.typeName("Supper") }
        models.keepAllNow()
        #expect(file.load() == .work(model.work), "written at once, not when the writer gets to it")
        await gate.open()
    }

    @Test func theUnfinishedPuzzleGoesWithItsSeries() async throws {
        defer { cleanUp() }
        let store = PuzzleStore(context: container.mainContext)
        let other = try store.createSeries(named: "Other")
        for id in [series.id, other.id] {
            let file = GuidedImportFile(seriesID: id, in: root)
            _ = file.load()
            try file.save(Guided.ready(), number: 1)
            try file.addPhoto(Data([1]), id: UUID())
        }
        try store.deleteSeries(other)
        GuidedImportModels.removeWorkOfDeletedSeries(context: container.mainContext, in: root)
        #expect(!FileManager.default.fileExists(atPath: root.appendingPathComponent(other.id.uuidString).path))
        #expect(FileManager.default.fileExists(atPath: root.appendingPathComponent(series.id.uuidString).path))
    }
}
