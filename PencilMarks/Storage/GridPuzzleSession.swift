// The open, in-memory form of one logic grid puzzle. Screens show what a
// session holds and change the puzzle only through its methods; every
// change is written back to the puzzle's `PuzzleRecord`.
//
// This file holds the state, when it is saved (`PuzzleParts` is what), and the few ways the rest of
// the session may change it. What the person can do is in the extensions:
// marks (+Marks), clues and notes (+Clues), checks and hints (+Check) and
// moving around (+Place).

import Foundation
import Observation
import SwiftData

/// How a check stands. A result goes as soon as a mark or a clue changes.
enum CheckState: Hashable, Sendable {
    case none
    /// Working out the answer, for a check or a hint.
    case checking
    case done(CheckResult)
    /// The clues don't lead to one answer, so nothing can be said.
    case failed

    static let failedText = "The app couldn't work out this puzzle, so it can't check your marks."
}

/// What asking for a hint gave.
enum HintState: Hashable, Sendable {
    case none
    case found(GridHint)
    /// Some marks are wrong, so there is no hint on top of them.
    case wrongMarks(CheckResult)
    /// Without made clues: marks that can't all be true.
    case disagree([CellAddress])
    case nothing

    /// The sentence for a hint that isn't one; nil for the others.
    var text: String? {
        switch self {
        case .none, .found: nil
        case let .wrongMarks(result): result.headline
        case let .disagree(squares): squares.count == 2 ? "Two of your marks disagree." : "Some of your marks disagree."
        case .nothing: "Your marks alone don't lead to another one. Try reading the clues again."
        }
    }
}

/// One logic grid puzzle while it is open: its shape, the person's marks,
/// clues, notes and help settings, and what the grid shows as a result.
@MainActor
@Observable
final class GridPuzzleSession {
    let record: PuzzleRecord
    let context: ModelContext
    @ObservationIgnored let slideTip: SlideTip
    @ObservationIgnored let now: () -> Date
    /// The clues as the app made them; empty when typed in or scanned, nil
    /// when the puzzle was saved before they were kept.
    let made: [MadeClue]?

    private(set) var definition: GridDefinition
    private(set) var title: String
    private(set) var work: GridWork
    private(set) var help: HelpSettings
    private(set) var clues: [Clue]
    private(set) var notes: String
    private(set) var isFinished: Bool
    /// Where the person is: section, clue and last tapped square.
    private(set) var place: PuzzlePlace
    /// What the grid shows: the person's marks with the switched-on help applied.
    private(set) var evaluation: GridEvaluation
    /// Why the most recent save failed, worded for the person. Nil when it
    /// worked, and once the person has read it. What wasn't saved goes with the next save.
    private(set) var saveError: String?
    /// Why the puzzle can only be looked at; nil when it can be changed.
    /// While it is set nothing changes here and nothing is saved.
    private(set) var lock: PuzzleLock?

    /// This puzzle's own changes to its items, over what its series says.
    private(set) var itemEdits: PuzzleItemEdits

    /// What taps do, until the person chooses something else.
    private(set) var tool: MarkTool = .everything
    /// Whether what the clue being read names is highlighted. Reading a
    /// clue switches it on again; it is not saved.
    var isHighlighting = true
    /// The line above the bottom bar.
    private(set) var status: PuzzleStatus?
    private(set) var check: CheckState = .none
    private(set) var hint: HintState = .none
    /// Squares to draw red, because the person asked to be shown them.
    private(set) var flagged: Set<CellAddress> = []
    /// The names and sections of each clue.
    private(set) var subjects: [Clue.ID: ClueSubject] = [:]

    /// The answer once worked out. In memory only, while the puzzle is open.
    @ObservationIgnored var answerKey: AnswerKey?
    /// Goes up when a check starts or its result can't count any more.
    @ObservationIgnored private(set) var checkRun = 0
    /// Writes the context to the store. Tests use one that fails.
    @ObservationIgnored private let saver: (ModelContext) throws -> Void
    /// The record as this session last read or wrote it.
    @ObservationIgnored private var seen: StoredPuzzleParts
    /// The parts as the record holds them.
    @ObservationIgnored private var written: PuzzleParts
    /// What waits for the end of `asOneSave`: parts or the place, or only the place.
    @ObservationIgnored private var isSaveDue = false
    @ObservationIgnored private var isPlaceDue = false
    /// How many `asOneSave` are running, one inside the other.
    @ObservationIgnored private var saveDepth = 0
    /// The last save failed, so the context holds changes the store doesn't.
    @ObservationIgnored private var hasUnsavedChanges = false
    /// The clue deleted last, and where it was, for bringing it back.
    @ObservationIgnored var deletedClue: (clue: Clue, index: Int, wasBeingRead: Bool)?

    /// Opens a saved logic grid puzzle where the person left it. Throws
    /// when the record is not a logic grid or its stored data cannot be read.
    init(record: PuzzleRecord, context: ModelContext, slideTip: SlideTip = SlideTip(),
         now: @escaping () -> Date = Date.init, saver: @escaping (ModelContext) throws -> Void = { try $0.save() }) throws {
        let isNewer = record.isFromNewerVersion
        guard record.kind == .logicGrid else {
            throw PuzzleStoreError(message: "This puzzle was made by a newer version of Pencil Marks.")
        }
        let decoder = JSONDecoder()
        let loadedDefinition: GridDefinition
        let loadedWork: GridWork
        let loadedHelp: HelpSettings
        let loadedClues: [Clue]
        let loadedEdits: PuzzleItemEdits
        do {
            loadedDefinition = try decoder.decode(GridDefinition.self, from: record.definitionData)
            loadedWork = try decoder.decode(GridWork.self, from: record.workData)
            loadedHelp = try decoder.decode(HelpSettings.self, from: record.helpData)
            loadedClues = try Clue.list(clues: record.cluesData, statements: record.statementsData, decoder: decoder)
            loadedEdits = try record.itemEditsData.map { try decoder.decode(PuzzleItemEdits.self, from: $0) } ?? PuzzleItemEdits()
        } catch {
            throw PuzzleStoreError(message: isNewer ? StoredFormat.cannotOpenMessage : "This puzzle's saved data couldn't be read.")
        }
        lock = isNewer ? .newerVersion : nil
        self.record = record
        self.context = context
        self.slideTip = slideTip
        self.now = now
        self.saver = saver
        // Neither of these is worth refusing to open a puzzle for.
        made = record.madeCluesData.map { (try? decoder.decode([MadeClue].self, from: $0)) ?? [] }
        let savedPlace = record.placeData.flatMap { try? decoder.decode(PuzzlePlace.self, from: $0) }
        definition = loadedDefinition
        work = loadedWork
        help = loadedHelp
        clues = loadedClues
        itemEdits = loadedEdits
        title = record.title
        notes = record.notes
        isFinished = record.isFinished
        seen = StoredPuzzleParts(record)
        written = PuzzleParts(definition: loadedDefinition, work: loadedWork, help: loadedHelp, clues: loadedClues,
                              itemEdits: loadedEdits, title: record.title, notes: record.notes, isFinished: record.isFinished)
        evaluation = GridInference.evaluate(definition: loadedDefinition, marks: loadedWork.marks, help: loadedHelp)
        place = PuzzlePlace(section: GridBlock(rowCategory: 0, columnCategory: 1), clueID: loadedClues.first?.id,
                            square: loadedWork.undoStack.last?.squares.first?.address, day: record.updatedAt)
        readSubjects()
        if let savedPlace {
            place = savedPlace
        } else if let section = place.square.flatMap(loadedDefinition.section(of:))
                    ?? place.clueID.flatMap({ subjects[$0]?.places.first?.section }) {
            place.section = section
        }
        place = place.fitted(to: loadedDefinition, clues: loadedClues)
        status = openingStatus()
    }

    // MARK: Ways to change the puzzle, for the extensions
    //
    // Each closure gets a copy, so it may read the session while changing it.

    /// Whether the puzzle may be changed now. Everything that changes it asks
    /// first, so that nothing seems to be done and is then lost. What another
    /// device saved is taken in before the answer, since a tap can come
    /// before the screen has heard of it. That can replace the marks and
    /// clues, so ask before reading a clue's place or anything else from them.
    func canChange() -> Bool {
        takeChangesFromOtherDevices()
        return lock == nil
    }

    /// Changes the marks, shows what they lead to, and saves. A check or a
    /// hint from before goes.
    func changeWork(_ change: (inout GridWork) -> Void) {
        guard canChange() else { return }
        var changed = work
        change(&changed)
        work = changed
        gridChanged()
    }

    func setHelp(_ newHelp: HelpSettings) {
        guard canChange() else { return }
        help = newHelp
        gridChanged()
    }

    /// Changes the list of clues and statements and saves; the statements stay last. When clues came, went or were
    /// reworded, what was worked out from them is done again.
    func changeClues(_ change: (inout [Clue]) -> Void) {
        guard canChange() else { return }
        let old = clues
        var changed = clues
        change(&changed)
        clues = Clue.inOrder(changed)
        if old.map(\.id) != clues.map(\.id) || old.map(\.text) != clues.map(\.text) {
            readSubjects()
            forgetCheck()
        }
        save()
    }

    func setNotes(_ newNotes: String) {
        guard canChange() else { return }
        notes = newNotes
        save()
    }

    func setFinished(_ finished: Bool) {
        guard canChange() else { return }
        isFinished = finished
        save()
    }

    /// Changes where the person is. Saved, but not as work on the puzzle. In
    /// a puzzle that can only be looked at, the person still moves around; it isn't saved.
    func changePlace(_ change: (inout PuzzlePlace) -> Void) {
        var changed = place
        change(&changed)
        changed.day = now()
        place = changed
        savePlace()
    }

    func say(_ status: PuzzleStatus?) { self.status = status }

    func use(_ tool: MarkTool) { self.tool = tool }

    func flag(_ squares: [CellAddress]) { flagged = Set(squares) }

    func showCheck(_ state: CheckState) { check = state }

    func showHint(_ state: HintState) { hint = state }

    /// Starts a check, dropping any that is still running. Its number
    /// tells whether the result still counts when it comes.
    func startCheck() -> Int {
        forgetCheck()
        check = .checking
        return checkRun
    }

    /// Drops a check's or hint's result, or the one being worked out.
    func forgetCheck() {
        checkRun += 1
        check = .none
        hint = .none
        flagged = []
    }

    // MARK: Names

    /// Renames the puzzle. Does nothing when the new title is empty.
    func rename(to newTitle: String) {
        guard !newTitle.trimmed.isEmpty, canChange() else { return }
        title = newTitle.trimmed
        save()
    }

    /// Replaces the puzzle's name and its category and item names with
    /// those in an edited draft. The grid keeps its size, so every mark,
    /// clue and note stays as it is. Returns false, changing nothing, when
    /// the draft has problems or is a different size. The names change in
    /// this puzzle only; its series keeps its own.
    @discardableResult
    func setNames(from draft: PuzzleDraft) -> Bool {
        guard canChange(), let renamed = definition.renamed(from: draft) else { return false }
        itemEdits.noteNewNames(from: definition.categories, to: renamed.categories)
        definition = renamed
        title = draft.cleaned.title
        readSubjects()
        // A result's sentences have the old names in them.
        forgetCheck()
        status = nil
        save()
        return true
    }

    /// Changes what this puzzle says about its items.
    func setItemEdits(_ edits: PuzzleItemEdits) {
        guard canChange(), edits != itemEdits else { return }
        itemEdits = edits
        save()
    }

    // MARK: Changes from another device

    /// Shows the puzzle as it now is in the store, when another device
    /// changed it while it was open here. Every change made here is saved at
    /// once, so there is nothing to lose. The person stays where they are.
    ///
    /// When what the other device saved can't be read, or a newer version
    /// of the app saved it, the puzzle is locked: this session would
    /// otherwise write its own, older parts over that work with the next
    /// change. What can't be read is not shown; the puzzle stays on screen
    /// as it was here. A later change that can be read is shown, and
    /// unlocks the puzzle unless it is from a newer version.
    func takeChangesFromOtherDevices() {
        guard !record.isDeleted, record.modelContext != nil else { return }
        guard StoredPuzzleParts(record) != seen || record.isFromNewerVersion != (lock == .newerVersion) else { return }
        guard let new = try? GridPuzzleSession(record: record, context: context, slideTip: slideTip, now: now, saver: saver) else {
            // What shows is still what was here, so its check and status stand.
            lock = record.isFromNewerVersion ? .newerVersion : .unreadableChange
            return
        }
        seen = StoredPuzzleParts(record)
        lock = new.lock
        definition = new.definition
        title = new.title
        work = new.work
        help = new.help
        clues = new.clues
        itemEdits = new.itemEdits
        notes = new.notes
        isFinished = new.isFinished
        written = new.written
        evaluation = new.evaluation
        answerKey = nil
        deletedClue = nil
        readSubjects()
        forgetCheck()
        place = place.fitted(to: definition, clues: clues)
        status = nil
    }

    // MARK: Saving

    private func gridChanged() {
        evaluation = GridInference.evaluate(definition: definition, marks: work.marks, help: help)
        forgetCheck()
        save()
    }

    private func readSubjects() {
        let originals = Dictionary((made ?? []).map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        subjects = Dictionary(clues.map { clue in
            // A reworded clue is read by its new words.
            let original = originals[clue.id].flatMap { $0.isUnchanged(clue) ? $0.clue : nil }
            return (clue.id, ClueSubject(text: clue.text, made: original, definition: definition))
        }, uniquingKeysWith: { first, _ in first })
    }

    private var parts: PuzzleParts {
        PuzzleParts(definition: definition, work: work, help: help, clues: clues, itemEdits: itemEdits,
                    title: title, notes: notes, isFinished: isFinished)
    }

    /// Saves everything `action` changes together at its end, so one thing
    /// the person does is one save, and never half of it. `action` can't
    /// wait for anything, so no other change comes in between.
    func asOneSave<Result>(_ action: () throws -> Result) rethrows -> Result {
        saveDepth += 1
        defer {
            saveDepth -= 1
            saveIfDue()
        }
        return try action()
    }

    private func savePlace() {
        isPlaceDue = true
        saveIfDue()
    }

    private func save() {
        isSaveDue = true
        saveIfDue()
    }

    private func saveIfDue() {
        guard saveDepth == 0, isSaveDue || isPlaceDue else { return }
        let savesPlace = isPlaceDue
        (isSaveDue, isPlaceDue) = (false, false)
        let parts = parts
        let isWork = parts != written
        guard isWork || savesPlace || hasUnsavedChanges else { return }
        write {
            if isWork {
                try parts.write(to: record, over: written)
                written = parts
                place.day = now()
                record.updatedAt = now()
                seen = StoredPuzzleParts(record)
            }
            record.placeData = try JSONEncoder().encode(place)
        }
    }

    /// The person has read `saveError`. A later save that fails tells them again.
    func acknowledgeSaveError() { saveError = nil }

    private func write(_ change: () throws -> Void) {
        // Nothing is written over what this version can't read.
        guard lock == nil else { return }
        guard !record.isDeleted, record.modelContext != nil else {
            saveError = "This puzzle has been deleted, so your latest change wasn't saved."
            return
        }
        do {
            try change()
            try saver(context)
            saveError = nil
            hasUnsavedChanges = false
        } catch {
            hasUnsavedChanges = true
            saveError = "Your latest change couldn't be saved. \(error.localizedDescription)"
        }
    }
}
