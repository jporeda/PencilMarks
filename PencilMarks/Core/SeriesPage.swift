// What a series' page lists: its folders with their puzzles, or one list,
// sorted and filtered as the person chose. Plain values, no storage or UI.

import Foundation

/// The order of puzzles inside a list.
enum PuzzleSort: String, CaseIterable, Hashable, Sendable {
    case lastWorkedOn, name, dateMade

    var title: String {
        switch self {
        case .lastWorkedOn: "Last Worked On"
        case .name: "Name"
        case .dateMade: "Date Made"
        }
    }

    /// Whether one puzzle is before another. Equal ones go by name and id, so the order never shuffles.
    func isBefore(_ first: LibraryPuzzle, _ second: LibraryPuzzle) -> Bool {
        switch self {
        case .lastWorkedOn where first.updatedAt != second.updatedAt: first.updatedAt > second.updatedAt
        case .dateMade where first.createdAt != second.createdAt: first.createdAt > second.createdAt
        default: NameOrder.isBefore((first.title, first.id), (second.title, second.id))
        }
    }
}

/// What the person chose for a series' page.
struct SeriesPageChoices: Hashable, Sendable {
    var sort: PuzzleSort = .lastWorkedOn
    var showsFolders = true
    /// Only puzzles with all of these tags; empty for every puzzle.
    var tagIDs: [UUID] = []
    /// An archived folder to list with the others, for a person who opened it from the Archive or from Search.
    var archivedFolderID: UUID?
}

/// One puzzle in a list.
struct PuzzleListItem: Identifiable, Hashable, Sendable {
    var puzzle: LibraryPuzzle
    /// The folder's name; nil in none. For lists that don't show folders.
    var folderTitle: String?
    /// The names of its tags, in the order they were given.
    var tagTitles: [String]

    var id: UUID { puzzle.id }
}

/// Some puzzles, in order, which can be shown as in progress and finished.
struct PuzzleGroup: Hashable, Sendable {
    let inProgress: [PuzzleListItem]
    let finished: [PuzzleListItem]

    init(_ items: [PuzzleListItem]) {
        inProgress = items.filter { !$0.puzzle.isFinished }
        finished = items.filter(\.puzzle.isFinished)
    }

    var count: Int { inProgress.count + finished.count }
    /// Whether there are enough finished puzzles to fold them to one row.
    var foldsFinished: Bool { finished.count > 3 }
    /// Every puzzle's id, folded ones too.
    var puzzleIDs: [UUID] { (inProgress + finished).map(\.id) }
}

/// One folder with its puzzles.
struct FolderGroup: Identifiable, Hashable, Sendable {
    let folder: LibraryFolder
    let puzzles: PuzzleGroup

    var id: UUID { folder.id }
    /// "4 puzzles, 2 in progress".
    var detail: String { OrganizeWording.folderDetail(count: puzzles.count, inProgress: puzzles.inProgress.count) }
}

/// Everything the page of one series lists. Archived folders and puzzles are left out.
struct SeriesPage: Hashable, Sendable {
    /// How the puzzles are laid out.
    enum Layout: Hashable, Sendable {
        /// The folders in their own order, then the puzzles in none.
        case folders([FolderGroup], loose: PuzzleGroup)
        /// In Progress and Finished.
        case sections(PuzzleGroup)
        /// One list under a heading, such as "150 puzzles" or "1 puzzle tagged Hard and Cozy".
        case oneList(heading: String, [PuzzleListItem])
    }

    let series: LibrarySeries
    let layout: Layout
    /// The puzzle last worked on that is not finished, whatever is chosen.
    let continuing: PuzzleListItem?
    /// How many puzzles the page has with no tag chosen.
    let puzzleCount: Int
    /// The puzzles shown with these choices, those in closed folders too: what Select All takes.
    let puzzleIDs: [UUID]

    /// Nil when the series is gone.
    init?(of seriesID: UUID, in library: LibraryContents, choices: SeriesPageChoices = .init()) {
        guard let series = library.series(seriesID) else { return nil }
        self.series = series
        // An archived series' own page shows what it has, so only the folder and the puzzle count here.
        let folders = library.folders(in: seriesID).filter { $0.archivedAt == nil || $0.id == choices.archivedFolderID }
        let folderIDs = Set(folders.map(\.id))
        let shown = library.puzzles(in: seriesID).filter { puzzle in
            puzzle.filing.archivedAt == nil && library.folder(of: puzzle).map { folderIDs.contains($0.id) } ?? true
        }
        puzzleCount = shown.count
        continuing = shown.filter { !$0.isFinished }.min(by: PuzzleSort.lastWorkedOn.isBefore).map(library.listItem)

        let tags = choices.tagIDs.compactMap(library.tag)
        let items = shown.filter { puzzle in tags.allSatisfy { puzzle.filing.tagIDs.contains($0.id) } }
            .sorted(by: choices.sort.isBefore).map(library.listItem)
        if !tags.isEmpty {
            layout = .oneList(heading: OrganizeWording.heading(count: items.count, tags: tags.map(\.title)), items)
        } else if choices.showsFolders, !folders.isEmpty {
            let byFolder = Dictionary(grouping: items) { library.folder(of: $0.puzzle)?.id }
            layout = .folders(folders.map { FolderGroup(folder: $0, puzzles: PuzzleGroup(byFolder[$0.id] ?? [])) },
                              loose: PuzzleGroup(byFolder[nil] ?? []))
        } else if choices.showsFolders || choices.sort == .lastWorkedOn {
            layout = .sections(PuzzleGroup(items))
        } else {
            layout = .oneList(heading: OrganizeWording.heading(count: items.count, tags: []), items)
        }
        puzzleIDs = items.map(\.id)
    }
}

extension LibraryContents {
    /// A puzzle as a list shows it.
    func listItem(_ puzzle: LibraryPuzzle) -> PuzzleListItem {
        PuzzleListItem(puzzle: puzzle, folderTitle: folder(of: puzzle)?.title, tagTitles: tags(of: puzzle).map(\.title))
    }
}
