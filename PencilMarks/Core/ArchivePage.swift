// What the Archive lists. Plain values, no storage or UI.

import Foundation

/// One row of the Archive.
struct ArchiveEntry: Identifiable, Hashable, Sendable {
    enum Kind: Hashable, Sendable { case series, folder, puzzle }

    let id: UUID
    let kind: Kind
    let title: String
    /// "9 puzzles, 2 folders", "From Manor, 6 puzzles", "From Manor, Chapter One" or "Not in a series".
    let detail: String
    /// What the row says once it is brought back, so there is room for it from the start.
    let backText: String
    /// The series to open for a folder; nil for a series and a puzzle.
    let seriesID: UUID?
    let archivedAt: Date
}

/// The Archive: only the outermost things, the newest first. What is inside
/// an archived series or folder is not listed again.
struct ArchivePage: Hashable, Sendable {
    let series: [ArchiveEntry]
    let folders: [ArchiveEntry]
    let puzzles: [ArchiveEntry]

    var isEmpty: Bool { series.isEmpty && folders.isEmpty && puzzles.isEmpty }

    /// For the home screen's row: "2 series, 1 folder, 2 puzzles".
    var summary: String {
        isEmpty ? "Nothing archived"
            : OrganizeWording.parts(series: series.count, folders: folders.count, puzzles: puzzles.count).joined(separator: ", ")
    }

    init(_ library: LibraryContents) {
        series = Self.newestFirst(library.series.compactMap { item in
            guard let day = item.archivedAt else { return nil }
            let inside = OrganizeWording.parts(series: 0, folders: library.folders(in: item.id).count,
                                               puzzles: library.puzzles(in: item.id).count).reversed()
            return ArchiveEntry(id: item.id, kind: .series, title: item.title,
                                detail: inside.isEmpty ? "No puzzles" : inside.joined(separator: ", "),
                                backText: library.backText(item), seriesID: nil, archivedAt: day)
        })
        folders = Self.newestFirst(library.folders.compactMap { item in
            let owner = library.series(item.seriesID)
            guard let day = item.archivedAt, owner?.archivedAt == nil else { return nil }
            let count = OrganizeWording.count(library.puzzles(inFolder: item.id).count, "puzzle")
            return ArchiveEntry(id: item.id, kind: .folder, title: item.title,
                                detail: (owner.map { "From \($0.title), " } ?? "") + count,
                                backText: library.backText(item), seriesID: item.seriesID, archivedAt: day)
        })
        puzzles = Self.newestFirst(library.puzzles.compactMap { item in
            let owner = library.series(item.seriesID), folder = library.folder(of: item)
            guard let day = item.filing.archivedAt, owner?.archivedAt == nil, folder?.archivedAt == nil else { return nil }
            let place = owner.map { "From " + [$0.title, folder?.title].compactMap { $0 }.joined(separator: ", ") }
            return ArchiveEntry(id: item.id, kind: .puzzle, title: item.title, detail: place ?? "Not in a series",
                                backText: library.backText(item), seriesID: nil, archivedAt: day)
        })
    }

    private static func newestFirst(_ entries: [ArchiveEntry]) -> [ArchiveEntry] {
        entries.sorted {
            $0.archivedAt == $1.archivedAt ? NameOrder.isBefore(($0.title, $0.id), ($1.title, $1.id)) : $0.archivedAt > $1.archivedAt
        }
    }
}
