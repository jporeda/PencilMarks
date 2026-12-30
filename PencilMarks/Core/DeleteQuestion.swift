// The question before something is deleted forever, with its counts.

import Foundation

/// The words of the alert, and whether it also offers the Archive.
struct DeleteQuestion: Hashable, Sendable {
    let title: String
    let text: String
    /// False when everything chosen is in the Archive already.
    let offersArchive: Bool

    /// Nil when nothing chosen is there any more. `categoryCount` is how
    /// many categories the chosen series have together, 0 when they can't be read,
    /// and `photoCount` how many photos.
    init?(about chosen: LibrarySelection, in library: LibraryContents, categoryCount: Int = 0, photoCount: Int = 0) {
        let series = library.series.filter { chosen.series.contains($0.id) }
        let folders = library.folders.filter { chosen.folders.contains($0.id) }
        let puzzles = library.puzzles.filter { chosen.puzzles.contains($0.id) }
        let titles = series.map(\.title) + folders.map(\.title) + puzzles.map(\.title)
        guard let only = titles.first else { return nil }
        let isOne = titles.count == 1
        let going = library.puzzlesDeleted(with: chosen)
        let inside = going.count { !chosen.puzzles.contains($0.id) }

        title = isOne ? "Delete “\(only)”?" : "Delete " + OrganizeWording.list(
            OrganizeWording.parts(series: series.count, folders: folders.count, puzzles: puzzles.count)) + "?"
        offersArchive = series.contains { $0.archivedAt == nil } || folders.contains { !library.isArchived($0) }
            || puzzles.contains { !library.isArchived($0) }

        var sentences: [String]
        if isOne, let item = series.first {
            sentences = [Self.sentence(about: item, in: library, categoryCount: categoryCount, photoCount: photoCount)]
        } else if isOne, folders.count == 1 {
            sentences = ["This deletes " + Self.list("the folder", puzzles: inside, more: []) + "."]
        } else if isOne {
            sentences = ["This deletes the puzzle and all your work on it."]
        } else {
            sentences = [inside == 0 ? "This deletes them and all your work on them."
                : "This deletes them, the \(OrganizeWording.count(inside, "puzzle")) in them and all your work on them."]
        }
        if !isOne, photoCount > 0 { sentences.append("Their \(OrganizeWording.count(photoCount, "photo")) \(photoCount == 1 ? "goes" : "go") too.") }
        if inside > 0, going.contains(where: { !library.tags(of: $0).isEmpty }) { sentences.append("Your tags stay.") }
        sentences.append("You can't undo this.")
        text = sentences.joined(separator: " ")
            + (offersArchive ? "\nArchive puts \(isOne ? "it" : "them") away and keeps everything." : "")
    }

    private static func sentence(about series: LibrarySeries, in library: LibraryContents, categoryCount: Int,
                                 photoCount: Int) -> String {
        let folders = library.folders(in: series.id), puzzles = library.puzzles(in: series.id)
        let more = [folders.isEmpty ? nil : "its " + OrganizeWording.count(folders.count, "folder"),
                    categoryCount == 0 ? nil : "its " + OrganizeWording.count(categoryCount, "category", "categories"),
                    photoCount == 0 ? nil : "its " + OrganizeWording.count(photoCount, "photo")]
        var text = "This deletes " + list("the series", puzzles: puzzles.count, more: more.compactMap { $0 })
        if series.archivedAt == nil {
            let hidden = OrganizeWording.parts(series: 0, folders: folders.count { $0.archivedAt != nil },
                                               puzzles: puzzles.count(where: library.isArchived))
            if !hidden.isEmpty { text += ", including " + OrganizeWording.list(hidden) + " in the Archive" }
        }
        return text + "."
    }

    /// "the series, its 20 puzzles and your work on them, its 4 folders and its 3 categories".
    private static func list(_ first: String, puzzles: Int, more: [String]) -> String {
        guard puzzles > 0 else { return OrganizeWording.list([first] + more) }
        let own = "its " + OrganizeWording.count(puzzles, "puzzle"), work = "your work on \(puzzles == 1 ? "it" : "them")"
        return OrganizeWording.list([first] + (more.isEmpty ? [own, work] : ["\(own) and \(work)"] + more))
    }
}

extension LibraryContents {
    /// The puzzles that go when these things are deleted forever: those
    /// chosen, and all that belong to a chosen series or folder.
    func puzzlesDeleted(with chosen: LibrarySelection) -> [LibraryPuzzle] {
        puzzles.filter { puzzle in
            chosen.puzzles.contains(puzzle.id) || puzzle.seriesID.map(chosen.series.contains) == true
                || folder(of: puzzle).map { chosen.folders.contains($0.id) } == true
        }
    }
}
