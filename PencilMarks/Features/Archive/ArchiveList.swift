// The rows of the open Archive. What was brought back stays in its place
// until the page is left, so nothing jumps and Undo is where the finger is.

import Foundation

/// One row: an archived thing, or one that was brought back while the page is open.
struct ArchiveRowItem: Identifiable, Hashable {
    let entry: ArchiveEntry
    /// Not in the Archive any more.
    var isBack = false

    var id: UUID { entry.id }
    var selection: LibrarySelection {
        switch entry.kind {
        case .series: LibrarySelection(series: [id])
        case .folder: LibrarySelection(folders: [id])
        case .puzzle: LibrarySelection(puzzles: [id])
        }
    }
}

/// The Archive's three groups while the page is open.
struct ArchiveList: Hashable {
    private(set) var series: [ArchiveRowItem] = []
    private(set) var folders: [ArchiveRowItem] = []
    private(set) var puzzles: [ArchiveRowItem] = []

    var all: [ArchiveRowItem] { series + folders + puzzles }
    var isEmpty: Bool { all.isEmpty }
    /// What can be selected: what is still in the Archive.
    var archivedIDs: Set<UUID> { Set(all.filter { !$0.isBack }.map(\.id)) }

    init(_ library: LibraryContents) { follow(library) }

    /// Takes in what changed. A row keeps its place; new ones go first in
    /// their group; one that was deleted, or that is inside something else
    /// that is archived now, goes.
    mutating func follow(_ library: LibraryContents) {
        let page = ArchivePage(library)
        let back = Set(library.series.filter { $0.archivedAt == nil }.map(\.id)
            + library.folders.filter { !library.isArchived($0) }.map(\.id)
            + library.puzzles.filter { !library.isArchived($0) }.map(\.id))
        series = Self.merged(series, with: page.series, back: back)
        folders = Self.merged(folders, with: page.folders, back: back)
        puzzles = Self.merged(puzzles, with: page.puzzles, back: back)
    }

    private static func merged(_ rows: [ArchiveRowItem], with entries: [ArchiveEntry], back: Set<UUID>) -> [ArchiveRowItem] {
        let fresh = Dictionary(entries.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        let kept = rows.compactMap { row -> ArchiveRowItem? in
            if let entry = fresh[row.id] { return ArchiveRowItem(entry: entry) }
            return back.contains(row.id) ? ArchiveRowItem(entry: row.entry, isBack: true) : nil
        }
        let known = Set(kept.map(\.id))
        return entries.filter { !known.contains($0.id) }.map { ArchiveRowItem(entry: $0) } + kept
    }

    /// The rows with these ids, as what an action on them takes.
    func selection(of ids: Set<UUID>) -> LibrarySelection {
        LibrarySelection(series: Set(series.map(\.id)).intersection(ids), folders: Set(folders.map(\.id)).intersection(ids),
                         puzzles: Set(puzzles.map(\.id)).intersection(ids))
    }
}
