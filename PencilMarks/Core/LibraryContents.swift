// Everything the library holds, as plain values: its series, folders,
// puzzles and tags, and the rules for what is archived. Lists for screens
// are made from this, so rows never hold something that has been deleted.

import Foundation

/// One saved series, without its lists.
struct LibrarySeries: Identifiable, Hashable, Sendable {
    var id: UUID
    var title: String
    var createdAt: Date = .distantPast
    var archivedAt: Date?
}

/// One folder of a series.
struct LibraryFolder: Identifiable, Hashable, Sendable {
    var id: UUID
    var seriesID: UUID
    var title: String
    /// Its place among the series' folders, lowest first. Numbers may be missing.
    var position: Int
    var createdAt: Date = .distantPast
    var archivedAt: Date?
}

/// One tag. Tags belong to the whole app.
struct LibraryTag: Identifiable, Hashable, Sendable {
    var id: UUID
    var title: String
    var createdAt: Date = .distantPast
}

/// Where a puzzle is kept: what organizing changes and Undo puts back.
struct PuzzleFiling: Hashable, Sendable {
    /// May name a folder that is gone; `LibraryContents.folder(of:)` treats that as none.
    var folderID: UUID?
    /// May name tags that are gone; `LibraryContents.tags(of:)` leaves those out.
    var tagIDs: [UUID] = []
    /// When the puzzle itself was archived. It may also be out of sight
    /// because its folder or series is (`LibraryContents.isArchived(_:)`).
    var archivedAt: Date?
}

/// One saved puzzle, without its clues and marks.
struct LibraryPuzzle: Identifiable, Hashable, Sendable {
    var id: UUID
    var title: String
    var summary: String = ""
    var createdAt: Date = .distantPast
    var updatedAt: Date = .distantPast
    var isFinished: Bool = false
    var seriesID: UUID?
    var filing = PuzzleFiling()
}

/// A series, folders and puzzles picked together, by id.
struct LibrarySelection: Hashable, Sendable {
    var series: Set<UUID> = []
    var folders: Set<UUID> = []
    var puzzles: Set<UUID> = []

    var isEmpty: Bool { series.isEmpty && folders.isEmpty && puzzles.isEmpty }
}

/// A copy of the library taken at one moment.
struct LibraryContents: Hashable, Sendable {
    /// By name.
    let series: [LibrarySeries]
    /// In each series' own order.
    let folders: [LibraryFolder]
    let puzzles: [LibraryPuzzle]
    /// By name.
    let tags: [LibraryTag]

    private let seriesByID: [UUID: LibrarySeries]
    private let foldersByID: [UUID: LibraryFolder]
    private let tagsByID: [UUID: LibraryTag]

    init(series: [LibrarySeries] = [], folders: [LibraryFolder] = [], puzzles: [LibraryPuzzle] = [],
         tags: [LibraryTag] = []) {
        self.series = series.sorted { NameOrder.isBefore(($0.title, $0.id), ($1.title, $1.id)) }
        self.folders = folders.sorted {
            if $0.position != $1.position { return $0.position < $1.position }
            if $0.createdAt != $1.createdAt { return $0.createdAt < $1.createdAt }
            return $0.id.uuidString < $1.id.uuidString
        }
        self.puzzles = puzzles
        self.tags = tags.sorted { NameOrder.isBefore(($0.title, $0.id), ($1.title, $1.id)) }
        seriesByID = Dictionary(series.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        foldersByID = Dictionary(folders.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        tagsByID = Dictionary(tags.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
    }

    // MARK: Finding

    func series(_ id: UUID?) -> LibrarySeries? { id.flatMap { seriesByID[$0] } }
    func folder(_ id: UUID?) -> LibraryFolder? { id.flatMap { foldersByID[$0] } }
    func tag(_ id: UUID?) -> LibraryTag? { id.flatMap { tagsByID[$0] } }

    /// The folder a puzzle is in. Nil for none, for one that is gone, and
    /// for one of another series.
    func folder(of puzzle: LibraryPuzzle) -> LibraryFolder? {
        folder(puzzle.filing.folderID).flatMap { $0.seriesID == puzzle.seriesID ? $0 : nil }
    }

    /// A puzzle's tags in the order they were given, without any that are gone.
    func tags(of puzzle: LibraryPuzzle) -> [LibraryTag] { puzzle.filing.tagIDs.compactMap(tag) }

    /// Every folder of a series in order, archived ones too.
    func folders(in seriesID: UUID) -> [LibraryFolder] { folders.filter { $0.seriesID == seriesID } }

    /// A series' folders in order, without archived ones.
    func openFolders(in seriesID: UUID) -> [LibraryFolder] { folders(in: seriesID).filter { $0.archivedAt == nil } }

    /// Every puzzle of a series, archived ones too.
    func puzzles(in seriesID: UUID) -> [LibraryPuzzle] { puzzles.filter { $0.seriesID == seriesID } }

    /// Every puzzle in a folder, archived ones too.
    func puzzles(inFolder id: UUID) -> [LibraryPuzzle] { puzzles.filter { folder(of: $0)?.id == id } }

    /// The folders last worked in, for a short list of them. A folder
    /// without puzzles counts from when it was made.
    func recentFolders(in seriesID: UUID, limit: Int = 3, except: UUID? = nil) -> [LibraryFolder] {
        let days = Dictionary(puzzles(in: seriesID).compactMap { puzzle in folder(of: puzzle).map { ($0.id, puzzle.updatedAt) } },
                              uniquingKeysWith: max)
        let ordered = openFolders(in: seriesID).filter { $0.id != except }.enumerated().sorted {
            let first = days[$0.element.id] ?? $0.element.createdAt, second = days[$1.element.id] ?? $1.element.createdAt
            return first == second ? $0.offset < $1.offset : first > second
        }
        return ordered.prefix(limit).map(\.element)
    }

    // MARK: Archived

    /// Whether a puzzle is left out of the usual lists: it, its folder or its series is archived.
    func isArchived(_ puzzle: LibraryPuzzle) -> Bool {
        puzzle.filing.archivedAt != nil || folder(of: puzzle)?.archivedAt != nil
            || series(puzzle.seriesID)?.archivedAt != nil
    }

    /// Whether a folder is left out of the usual lists: it or its series is archived.
    func isArchived(_ folder: LibraryFolder) -> Bool {
        folder.archivedAt != nil || series(folder.seriesID)?.archivedAt != nil
    }

    // MARK: Home

    /// The series on the home screen and in pickers, by name.
    var openSeries: [LibrarySeries] { series.filter { $0.archivedAt == nil } }

    /// The puzzles that are not archived, in any series or none.
    var openPuzzles: [LibraryPuzzle] { puzzles.filter { !isArchived($0) } }

    /// The puzzles on the home screen: in no saved series and not archived.
    var openLoosePuzzles: [LibraryPuzzle] { openPuzzles.filter { series($0.seriesID) == nil } }
}

/// The order of names in lists: ignoring capitals, with numbers by size, so
/// "Manor 9" is before "Manor 87". Equal names are told apart by id, so the order never shuffles.
enum NameOrder {
    static func isBefore(_ first: (title: String, id: UUID), _ second: (title: String, id: UUID)) -> Bool {
        let order = first.title.localizedStandardCompare(second.title)
        return order == .orderedSame ? first.id.uuidString < second.id.uuidString : order == .orderedAscending
    }
}
