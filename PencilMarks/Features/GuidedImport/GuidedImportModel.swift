// The guided photo import of one series, under its screens: the unfinished
// puzzle, the photos that are being read, and saving. The screens read its
// properties and change the puzzle only through its methods.

import Foundation
import Observation
import SwiftData

/// Takes photos through reading, keeps the unfinished puzzle in its file after every change,
/// and saves the puzzle with its series. Get one from `GuidedImportModels`, so a series has
/// one at a time: reading goes on after its screen is closed.
///
/// Photos are read one after the other, away from the main thread, in the order they were
/// taken. A photo is kept in a file until it is read and deleted then, also when reading
/// fails. A reading that ends after its photo stopped waiting (Stop, Start Over, a newer
/// photo of the same thing) changes nothing.
@MainActor @Observable
final class GuidedImportModel {
    /// Reads the text and cards of one picture.
    typealias Reader = @Sendable (Data) async throws -> ImportReadResult

    /// Whether the unfinished puzzle could be opened.
    enum Status: Equatable {
        case open
        /// What was kept can't be read. Nothing changes until `startOver()` or `tryAgain()`.
        case unreadable
    }

    /// A photo that gave nothing to check.
    struct ReadProblem: Equatable {
        let purpose: GuidedPhotoPurpose
        /// Nil when no words were found; otherwise why the photo couldn't be read.
        let reason: String?
    }

    /// What `save()` did.
    enum SaveOutcome {
        case saved(PuzzleRecord)
        /// The series says something else now. `work.place` is the differences to choose from.
        case needsChoices
        case failed(String)
    }

    /// A second tap this soon after "Use All" is part of a double tap, and takes nothing out.
    static let doubleTapInterval: TimeInterval = 0.35

    let seriesID: UUID
    private(set) var work = GuidedImport()
    private(set) var status = Status.open
    /// The photo that is being read now.
    private(set) var reading: GuidedPhoto?
    private(set) var readProblem: ReadProblem?
    /// Why the unfinished puzzle couldn't be kept, in words; nil when it is.
    private(set) var fileProblem: String?
    /// What VoiceOver is told: "Reading the photo", "4 items read, 1 to check".
    private(set) var announcement: String?
    /// The series' name and categories as they were at the last `refreshSeries()`.
    private(set) var seriesName = ""
    private(set) var lists: [SeriesList] = []
    private(set) var lastPuzzle: LastPuzzleChoices?
    /// The name of the folder the puzzle goes in; nil for none, or for one that is gone or archived.
    private(set) var folderName: String?
    /// The name of the puzzle saved just before this one, after Save and Next Puzzle.
    private(set) var savedTitle: String?
    /// Called when no photo waits any more.
    @ObservationIgnored var onIdle: (() -> Void)?

    @ObservationIgnored private let store: PuzzleStore
    /// Kept so the store is there for as long as a photo is being read, whatever else lets go of it.
    @ObservationIgnored private let container: ModelContainer
    @ObservationIgnored private let file: GuidedImportFile
    @ObservationIgnored private let reader: Reader
    @ObservationIgnored private let isKnownWord: (String) -> Bool
    @ObservationIgnored private let now: () -> Date
    /// Numbers each reading, so only the one that is wanted may change anything.
    @ObservationIgnored private var token = 0
    @ObservationIgnored private var readTask: Task<Void, Never>?
    @ObservationIgnored private var saveNumber = 0
    @ObservationIgnored private var unsaved: GuidedImport?
    @ObservationIgnored private var writer: Task<Void, Never>?
    @ObservationIgnored private var lastUse: (list: SeriesList.ID, time: Date)?

    /// Opens the series' unfinished puzzle, or starts one in `folderID`, and goes on reading the photos that waited.
    init(seriesID: UUID, folderID: UUID? = nil, context: ModelContext, file: GuidedImportFile? = nil,
         reader: @escaping Reader = { try await ImportDocumentReader().read(.pictures([$0])) },
         isKnownWord: ((String) -> Bool)? = nil, now: @escaping () -> Date = Date.init) {
        self.seriesID = seriesID
        store = PuzzleStore(context: context)
        container = context.container
        self.file = file ?? GuidedImportFile(seriesID: seriesID)
        self.reader = reader
        self.isKnownWord = isKnownWord ?? KnownWords().contains
        self.now = now
        work = GuidedImport(folderID: folderID)
        load()
    }

    var isReading: Bool { reading != nil || !work.waiting.isEmpty }

    /// What stops saving, with the series as it is now.
    var blocks: [GuidedBlock] { work.blocks(lists: lists) }

    var nextStep: GuidedStep { work.nextStep(lists: lists) }

    /// The category of the series a category of the puzzle goes to, or nil for a new one.
    func list(for category: GuidedCategory) -> SeriesList? {
        lists.first { $0.name.nameKey == category.name.nameKey }
    }

    // MARK: Changing the puzzle

    /// Makes a change to the unfinished puzzle and keeps it. A photo taken out of `waiting` is deleted.
    func change(_ edit: (inout GuidedImport) -> Void) {
        guard status == .open else { return }
        let before = work
        edit(&work)
        guard work != before else { return }
        let waiting = Set(work.waiting.map(\.id))
        for photo in before.waiting where !waiting.contains(photo.id) { file.removePhoto(photo.id) }
        if let reading, !waiting.contains(reading.id) { abandonReading() }
        keep()
        readNext()
    }

    /// Puts a category of the series in the puzzle with all its items, or takes it out again:
    /// the saved list's "Use All" and "Take Out". The second tap of a double tap does nothing.
    func toggleUse(of list: SeriesList) {
        if let used = work.categoryUsing(listNamed: list.name) {
            if let lastUse, lastUse.list == list.id, now().timeIntervalSince(lastUse.time) < Self.doubleTapInterval { return }
            change { $0.remove(used.id) }
        } else if work.canUseAll(list) {
            change { $0.use(list.items, of: list) }
            lastUse = (list.id, now())
            announcement = "\(list.name) added"
        }
    }

    /// Reads the series again: its name, its categories and what its newest puzzle offers.
    func refreshSeries() {
        guard let record = try? store.series(withID: seriesID), let series = try? record.series() else { return }
        seriesName = series.name
        lists = series.lists
        lastPuzzle = try? store.lastPuzzleChoices(inSeriesWithID: seriesID)
        folderName = work.folderID.flatMap { try? store.openFolder(withID: $0, in: record) }?.title
    }

    /// "The Lantern Supper was saved in Chapter Two. This is a new puzzle.", right after Save and Next Puzzle.
    var savedMessage: String? {
        savedTitle.map { "\($0) was saved in \(folderName ?? seriesName). This is a new puzzle." }
    }

    /// What the docks and rows are worked out from, with the camera's state as the screen knows it.
    func facts(cameraOff: String?) -> GuidedFacts {
        GuidedFacts(work: work, lists: lists, series: seriesName, cameraOff: cameraOff, readProblem: readProblem?.purpose, saved: savedMessage)
    }

    // MARK: Photos

    /// Takes photos, in the order given, to read them one after the other. Each is the data of
    /// an image file. A photo of something again takes the place of one that still waits for the same.
    func add(_ pictures: [Data], for purpose: GuidedPhotoPurpose) {
        guard status == .open, !pictures.isEmpty else { return }
        var photos: [GuidedPhoto] = []
        for (index, picture) in pictures.enumerated() {
            let photo = GuidedPhoto(purpose: index == 0 ? purpose : Self.following(purpose), isAlone: pictures.count == 1)
            do {
                try file.addPhoto(picture, id: photo.id)
                photos.append(photo)
            } catch {
                fileProblem = "The photo couldn't be kept. \(error.localizedDescription)"
                break
            }
        }
        guard !photos.isEmpty else { return }
        readProblem = nil
        change { work in
            if purpose == .cluesAgain || { if case .again = purpose { true } else { false } }() {
                work.waiting.removeAll { $0.purpose == purpose }
            }
            work.waiting += photos
        }
    }

    /// What the photos after the first of one scan are for.
    private static func following(_ purpose: GuidedPhotoPurpose) -> GuidedPhotoPurpose {
        switch purpose {
        case .again(let id): .rest(of: id)
        case .cluesAgain: .clues
        case .category, .rest, .clues: purpose
        }
    }

    /// Stops reading at once. The photos that wait are dropped; what was read before stays.
    func stop() {
        abandonReading()
        change { $0.waiting = [] }
    }

    func dismissReadProblem() { readProblem = nil }

    private func abandonReading() {
        token += 1
        readTask?.cancel()
        readTask = nil
        reading = nil
    }

    /// Starts reading the first photo that waits, when none is being read.
    private func readNext() {
        guard status == .open, reading == nil else { return }
        guard let photo = work.waiting.first else {
            onIdle?()
            return
        }
        reading = photo
        token += 1
        announcement = "Reading the photo"
        let current = token, file = file, reader = reader
        readTask = Task {
            let result: Result<ImportReadResult, any Error> = await Task.detached(priority: .userInitiated) {
                guard let data = file.photo(photo.id) else { return .failure(ImportReadError.notAPicture) }
                do { return .success(try await reader(data)) } catch { return .failure(error) }
            }.value
            self.finish(photo, current, result)
        }
    }

    private func finish(_ photo: GuidedPhoto, _ current: Int, _ result: Result<ImportReadResult, any Error>) {
        // A reading that isn't wanted any more changes nothing, however late it ends.
        guard current == token, reading?.id == photo.id else { return }
        reading = nil
        readTask = nil
        file.removePhoto(photo.id)
        switch result {
        case .failure(let error):
            readProblem = ReadProblem(purpose: photo.purpose, reason: error.localizedDescription)
            change { $0.waiting.removeAll { $0.id == photo.id } }
        case .success(let read):
            var cards = read.cards.first
            cards?.markUnknownWords(isKnownWord)
            refreshSeries()
            var taken = GuidedTaken.noWords
            change { taken = $0.take(GuidedRead(text: ImportTextCleaner.clean(read.text), cards: cards), for: photo, lists: lists) }
            show(taken, for: photo)
        }
        readNext()
    }

    /// Says what was read, and opens it when the person is waiting on the puzzle page.
    private func show(_ taken: GuidedTaken, for photo: GuidedPhoto) {
        switch taken {
        case .category(let id):
            guard let category = work.category(id) else { return }
            let count = category.found.items.count, open = category.found.questions.count - category.answered
            announcement = "\(count) \(count == 1 ? "item" : "items") read" + (open > 0 ? ", \(open) to check" : "")
            if work.place == .puzzle { change { $0.place = category.openQuestion == nil ? .category(id) : .question(id) } }
        case .clues(let count):
            announcement = count == 1 ? "1 clue found" : "\(count) clues found"
            if work.place == .puzzle, photo.purpose == .clues || photo.purpose == .cluesAgain { change { $0.place = .clues } }
        case .asked(let page):
            announcement = "This looks like clues"
            if work.place == .puzzle { change { $0.place = .unknownPage(page) } }
        case .noWords:
            readProblem = ReadProblem(purpose: photo.purpose, reason: nil)
            announcement = "No words found"
        }
    }

    // MARK: Keeping the unfinished puzzle

    private func load() {
        switch file.load() {
        case .none:
            status = .open
        case .work(let kept):
            status = .open
            work = kept
            // A photo with no file, as after a restore from a backup, can't be read any more.
            let photos = Set(file.photoIDs()), waiting = Set(kept.waiting.map(\.id))
            work.waiting.removeAll { !photos.contains($0.id) }
            for photo in photos.subtracting(waiting) { file.removePhoto(photo) }
        case .unreadable:
            status = .unreadable
        }
        refreshSeries()
        readNext()
    }

    /// Reads what was kept again, after it couldn't be read.
    func tryAgain() {
        guard status == .unreadable else { return }
        load()
    }

    /// Writes the puzzle away from the main thread. Changes that come meanwhile are written together.
    private func keep() {
        saveNumber += 1
        unsaved = work
        guard writer == nil else { return }
        writer = Task {
            while let next = unsaved {
                let number = saveNumber, file = file
                unsaved = nil
                fileProblem = await Task.detached { Self.write(next, number, to: file) }.value
            }
            writer = nil
        }
    }

    /// Writes the puzzle before going on: when the screen closes or the app leaves the foreground.
    func keepNow() {
        guard status == .open else { return }
        unsaved = nil
        fileProblem = Self.write(work, saveNumber, to: file)
    }

    /// Waits until no photo is being read and everything changed so far is written. For tests.
    func settled() async {
        while let task = readTask { await task.value }
        await writer?.value
    }

    private nonisolated static func write(_ work: GuidedImport, _ number: Int, to file: GuidedImportFile) -> String? {
        do {
            try file.save(work, number: number)
            return nil
        } catch {
            return "What you did couldn't be kept on this iPhone. \(error.localizedDescription)"
        }
    }

    /// Throws the unfinished puzzle away, with its photos: also one that can't be read. The series is as it was.
    func startOver() {
        abandonReading()
        unsaved = nil
        saveNumber += 1
        do {
            try file.startOver(number: saveNumber)
        } catch {
            fileProblem = "The puzzle couldn't be removed. \(error.localizedDescription)"
            return
        }
        work = GuidedImport(folderID: status == .open ? work.folderID : nil)
        status = .open
        readProblem = nil
        fileProblem = nil
        savedTitle = nil
        refreshSeries()
        onIdle?()
    }

    // MARK: Saving the puzzle

    /// Saves the puzzle and what it adds to the series in one save, or nothing. Afterwards the
    /// unfinished puzzle is gone, and a new one is started in the same folder with nothing else.
    func save() -> SaveOutcome {
        guard status == .open else { return .failed(GuidedImportFileError.unreadable.localizedDescription) }
        do {
            let record = try store.saveGuidedPuzzle(work, inSeriesWithID: seriesID)
            let folder = work.folderID
            startOver()
            if fileProblem != nil {
                // The puzzle is saved, so what was kept of it must not come back as unfinished.
                work = GuidedImport(folderID: folder)
                keepNow()
            }
            savedTitle = record.title
            return .saved(record)
        } catch GuidedSaveProblem.differences(let categories) {
            refreshSeries()
            if let first = categories.first { change { $0.place = .differences(first) } }
            return .needsChoices
        } catch {
            return .failed(error.localizedDescription)
        }
    }
}
