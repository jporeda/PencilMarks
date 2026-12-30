// What can stop a change to folders, tags or the Archive, worded for the person.

import Foundation

/// Why something could not be organized as asked. Nothing is changed when one is thrown.
enum OrganizeProblem: LocalizedError, Hashable, Sendable {
    case missingFolderName
    case missingTagName
    case missingPuzzleName
    case folderNameTaken(series: String, folder: String, isArchived: Bool)
    case tagNameTaken(String)
    case seriesGone
    case folderGone
    case tagGone
    case puzzleGone
    /// The puzzles chosen are not all in the series of the folder.
    case severalSeries
    /// Only an archived folder can be deleted with its puzzles.
    case folderNotArchived(String)
    /// Undo found something other than what the action left.
    case changedSince
    /// Undo would bring back a name that is used by now.
    indirect case cannotUndo(OrganizeProblem)

    var errorDescription: String? {
        switch self {
        case .missingFolderName: "The folder needs a name."
        case .missingTagName: "The tag needs a name."
        case .missingPuzzleName: "The puzzle needs a name."
        case .folderNameTaken(let series, let folder, let isArchived):
            "\(series) already has a folder called \(folder)." + (isArchived ? " It is in the Archive." : "")
        case .tagNameTaken(let tag): "You already have a tag called \(tag)."
        case .seriesGone: "That series has been deleted."
        case .folderGone: "That folder has been deleted."
        case .tagGone: "That tag has been deleted."
        case .puzzleGone: "That puzzle has been deleted."
        case .severalSeries: "Choose puzzles of one series to move them."
        case .folderNotArchived(let folder): "\(folder) is not in the Archive any more."
        case .changedSince: "This can't be undone. It has been changed since."
        case .cannotUndo(let problem): "This can't be undone. \(problem.errorDescription ?? "")"
        }
    }
}

extension LibraryContents {
    /// What stops a series having a folder with this name, or nil when it
    /// can: a new one, or the one with the id given.
    func problemWithFolder(named name: String, in seriesID: UUID, replacing id: UUID? = nil) -> OrganizeProblem? {
        guard let series = series(seriesID) else { return .seriesGone }
        if name.trimmed.isEmpty { return .missingFolderName }
        let taken = folders(in: seriesID).first { $0.id != id && $0.title.nameKey == name.nameKey }
        return taken.map { .folderNameTaken(series: series.title, folder: $0.title, isArchived: $0.archivedAt != nil) }
    }

    /// The same for a tag of the app.
    func problemWithTag(named name: String, replacing id: UUID? = nil) -> OrganizeProblem? {
        if name.trimmed.isEmpty { return .missingTagName }
        return tags.first { $0.id != id && $0.title.nameKey == name.nameKey }.map { .tagNameTaken($0.title) }
    }
}
