// A change to where things are kept, as data: what each thing was and what
// it becomes. The same change turned round is its Undo.

import Foundation

/// What happens to one thing. `before` is nil for one that is made, `after` for one that goes.
struct OrganizeStep<Value: Hashable & Sendable>: Hashable, Sendable {
    let id: UUID
    let before: Value?
    let after: Value?

    var reversed: Self { Self(id: id, before: after, after: before) }
}

/// Whether a series is archived.
struct SeriesFiling: Hashable, Sendable {
    var archivedAt: Date?
}

/// Everything one action changes, saved in one step by `PuzzleStore`.
struct OrganizeChange: Hashable, Sendable {
    private(set) var series: [OrganizeStep<SeriesFiling>] = []
    private(set) var folders: [OrganizeStep<LibraryFolder>] = []
    private(set) var puzzles: [OrganizeStep<PuzzleFiling>] = []
    private(set) var tags: [OrganizeStep<LibraryTag>] = []
    /// The puzzles' own names.
    private(set) var puzzleNames: [OrganizeStep<String>] = []

    var isEmpty: Bool { series.isEmpty && folders.isEmpty && puzzles.isEmpty && tags.isEmpty && puzzleNames.isEmpty }

    var reversed: OrganizeChange {
        var change = OrganizeChange()
        change.series = series.map(\.reversed)
        change.folders = folders.map(\.reversed)
        change.puzzles = puzzles.map(\.reversed)
        change.tags = tags.map(\.reversed)
        change.puzzleNames = puzzleNames.map(\.reversed)
        return change
    }

    // MARK: Making one. A value left as it was is not a step.

    mutating func edit(_ item: LibrarySeries, _ edit: (inout SeriesFiling) -> Void) {
        let before = SeriesFiling(archivedAt: item.archivedAt)
        var after = before
        edit(&after)
        if after != before { series.append(.init(id: item.id, before: before, after: after)) }
    }

    mutating func edit(_ item: LibraryFolder, _ edit: (inout LibraryFolder) -> Void) {
        var after = item
        edit(&after)
        if after != item { folders.append(.init(id: item.id, before: item, after: after)) }
    }

    mutating func edit(_ item: LibraryPuzzle, _ edit: (inout PuzzleFiling) -> Void) {
        var after = item.filing
        edit(&after)
        if after != item.filing { puzzles.append(.init(id: item.id, before: item.filing, after: after)) }
    }

    mutating func rename(_ item: LibraryPuzzle, to name: String) {
        if name != item.title { puzzleNames.append(.init(id: item.id, before: item.title, after: name)) }
    }

    mutating func edit(_ item: LibraryTag, _ edit: (inout LibraryTag) -> Void) {
        var after = item
        edit(&after)
        if after != item { tags.append(.init(id: item.id, before: item, after: after)) }
    }

    mutating func add(_ folder: LibraryFolder) { folders.append(.init(id: folder.id, before: nil, after: folder)) }
    mutating func add(_ tag: LibraryTag) { tags.append(.init(id: tag.id, before: nil, after: tag)) }
    mutating func remove(_ folder: LibraryFolder) { folders.append(.init(id: folder.id, before: folder, after: nil)) }
    mutating func remove(_ tag: LibraryTag) { tags.append(.init(id: tag.id, before: tag, after: nil)) }

    // MARK: Whether it can still be done

    /// What stops this change being made to a library, or nil. Everything
    /// must be as the change expects it, so an Undo puts back exactly what
    /// was there or does nothing.
    func problem(in library: LibraryContents) -> OrganizeProblem? {
        let puzzlesByID = Dictionary(library.puzzles.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        let isAsExpected = series.allSatisfy { step in
            library.series(step.id).map { SeriesFiling(archivedAt: $0.archivedAt) } == step.before
        } && folders.allSatisfy { library.folder($0.id) == $0.before }
            && puzzles.allSatisfy { puzzlesByID[$0.id]?.filing == $0.before }
            && tags.allSatisfy { library.tag($0.id) == $0.before }
            && puzzleNames.allSatisfy { puzzlesByID[$0.id]?.title == $0.before }
        guard isAsExpected else { return .changedSince }
        return nameProblem(in: library) ?? linkProblem(in: library, puzzlesByID)
    }

    /// A name that something else has by now.
    private func nameProblem(in library: LibraryContents) -> OrganizeProblem? {
        for case let folder? in folders.map(\.after) {
            if let problem = library.problemWithFolder(named: folder.title, in: folder.seriesID, replacing: folder.id) {
                return problem
            }
        }
        for case let tag? in tags.map(\.after) {
            if let problem = library.problemWithTag(named: tag.title, replacing: tag.id) { return problem }
        }
        return nil
    }

    /// A puzzle that would go in a folder or get a tag that is gone, or
    /// something that would go while puzzles outside the change use it.
    private func linkProblem(in library: LibraryContents, _ puzzlesByID: [UUID: LibraryPuzzle]) -> OrganizeProblem? {
        let changedFolders = Dictionary(folders.map { ($0.id, $0.after) }, uniquingKeysWith: { _, last in last })
        let changedTags = Dictionary(tags.map { ($0.id, $0.after) }, uniquingKeysWith: { _, last in last })
        for step in puzzles {
            guard let after = step.after else { continue }
            // One going back in the Archive may name a folder that is gone, as it did before.
            if let id = after.folderID, id != step.before?.folderID, after.archivedAt == nil {
                guard let folder = changedFolders[id] ?? library.folder(id) else { return .folderGone }
                guard folder.seriesID == puzzlesByID[step.id]?.seriesID else { return .severalSeries }
            }
            for id in after.tagIDs where step.before?.tagIDs.contains(id) != true {
                guard changedTags[id] ?? library.tag(id) != nil else { return .tagGone }
            }
        }
        let removedFolders = Set(folders.filter { $0.after == nil }.map(\.id))
        let removedTags = Set(tags.filter { $0.after == nil }.map(\.id))
        guard !removedFolders.isEmpty || !removedTags.isEmpty else { return nil }
        let changedPuzzles = Set(puzzles.map(\.id))
        let isUsed = library.puzzles.contains { puzzle in
            !changedPuzzles.contains(puzzle.id)
                && (puzzle.filing.folderID.map(removedFolders.contains) == true
                    || !removedTags.isDisjoint(with: puzzle.filing.tagIDs))
        }
        return isUsed ? .changedSince : nil
    }
}

/// A change with the words for the bar that says it was done.
struct OrganizePlan: Hashable, Sendable {
    var change: OrganizeChange
    var message: String
}

/// What takes one action back. A screen holds it while its Undo bar shows
/// and gives it to `PuzzleStore.undo(_:)`. It is never saved.
struct OrganizeUndo: Hashable, Sendable {
    /// What was done, for the bar: "Moved 3 puzzles to Lantern Nights."
    let message: String
    let change: OrganizeChange

    /// How many puzzles the action changed, to tell a large one.
    var puzzleCount: Int { change.puzzles.count }
}
