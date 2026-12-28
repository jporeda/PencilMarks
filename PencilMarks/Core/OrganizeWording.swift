// Words for counts, lists and actions on folders, tags and the Archive.

import Foundation

/// Wording shared by the lists, the Undo bar and the questions before deleting.
enum OrganizeWording {
    static let notInAFolder = "Not in a Folder"

    /// "1 puzzle", "3 puzzles".
    static func count(_ number: Int, _ word: String, _ plural: String? = nil) -> String {
        "\(number) \(number == 1 ? word : plural ?? word + "s")"
    }

    /// "Hard", "Hard and Cozy", "Hard, Cozy and Long".
    static func list(_ parts: [String]) -> String {
        guard let last = parts.last, parts.count > 1 else { return parts.first ?? "" }
        return parts.dropLast().joined(separator: ", ") + " and " + last
    }

    /// The counts that are not 0, series first: "2 series", "1 folder", "2 puzzles".
    static func parts(series: Int, folders: Int, puzzles: Int) -> [String] {
        [(series, count(series, "series", "series")), (folders, count(folders, "folder")), (puzzles, count(puzzles, "puzzle"))]
            .filter { $0.0 > 0 }.map(\.1)
    }

    /// "150 puzzles", "1 puzzle tagged Hard and Cozy", "No puzzle with all 3 tags".
    static func heading(count number: Int, tags: [String]) -> String {
        guard !tags.isEmpty else { return count(number, "puzzle") }
        return (number == 0 ? "No puzzle" : count(number, "puzzle")) + tagged(tags)
    }

    /// The end of a heading: " tagged Hard and Cozy". Only two names have
    /// room in its two lines; of more it says how many.
    static func tagged(_ tags: [String]) -> String {
        switch tags.count {
        case 0: ""
        case 1, 2: " tagged " + list(tags)
        default: " with all \(tags.count) tags"
        }
    }

    /// "4 puzzles, 2 in progress", "8 puzzles, all finished", "No puzzles yet".
    static func folderDetail(count number: Int, inProgress: Int) -> String {
        guard number > 0 else { return "No puzzles yet" }
        return count(number, "puzzle") + (inProgress > 0 ? ", \(inProgress) in progress" : number == 1 ? ", finished" : ", all finished")
    }

    static func archived(folder: String, puzzles: Int) -> String {
        puzzles == 0 ? "\(folder) is in the Archive."
            : "\(folder) and its \(count(puzzles, "puzzle")) are in the Archive."
    }

    static func moved(count number: Int, to folder: String?) -> String {
        let place = folder ?? "“\(notInAFolder)”"
        return number == 1 ? "Moved to \(place)." : "Moved \(count(number, "puzzle")) to \(place)."
    }

    static func deleted(folder: String, puzzles: Int) -> String {
        let gone = "Deleted the folder \(folder)."
        if puzzles == 0 { return gone }
        return gone + " Its \(count(puzzles, "puzzle")) \(puzzles == 1 ? "is" : "are") now in “\(notInAFolder)”."
    }

    static func deleted(tag: String, puzzles: Int) -> String {
        let gone = "Deleted the tag \(tag)."
        if puzzles == 0 { return gone }
        return gone + " Its \(count(puzzles, "puzzle")) \(puzzles == 1 ? "is" : "are") still there."
    }

    static func tagged(_ tag: String, isOn: Bool, count number: Int) -> String {
        let done = isOn ? "Added the tag \(tag)" : "Removed the tag \(tag)"
        return number == 1 ? done + "." : done + (isOn ? " to " : " from ") + count(number, "puzzle") + "."
    }
}
