// How much each tag is used, and which of some chosen puzzles have it.

import Foundation

/// One tag with its counts.
struct TagUse: Identifiable, Hashable, Sendable {
    let tag: LibraryTag
    /// The puzzles with it on the page of a series; nil when no series is asked about.
    let hereCount: Int?
    /// Every puzzle with it, archived ones too.
    let allCount: Int

    var id: UUID { tag.id }

    /// "3 here, 12 in all", or "12 puzzles". "Not used" when no puzzle has it.
    var detail: String {
        guard allCount > 0 else { return "Not used" }
        return hereCount.map { "\($0) here, \(allCount) in all" } ?? OrganizeWording.count(allCount, "puzzle")
    }
}

/// How many of some chosen puzzles have a tag.
struct TagShare: Identifiable, Hashable, Sendable {
    enum State: Hashable, Sendable { case none, some, all }

    let tag: LibraryTag
    let count: Int
    let total: Int

    var id: UUID { tag.id }
    var state: State { count == 0 ? .none : count == total ? .all : .some }

    /// "Hard is on all 3." or "Cozy is on 1 of 3."; nil when none has it.
    var sentence: String? {
        switch state {
        case .none: nil
        case .some: "\(tag.title) is on \(count) of \(total)."
        case .all: "\(tag.title) is on all \(total)."
        }
    }
}

extension LibraryContents {
    /// Every tag by name, with how many puzzles have it: on the page of a series, and in all.
    func tagUses(in seriesID: UUID? = nil) -> [TagUse] {
        var here: [UUID: Int] = [:], all: [UUID: Int] = [:]
        for puzzle in puzzles {
            // On an archived series' own page its puzzles count.
            let isHere = seriesID != nil && puzzle.seriesID == seriesID && puzzle.filing.archivedAt == nil
                && folder(of: puzzle)?.archivedAt == nil
            for tag in Set(puzzle.filing.tagIDs) {
                all[tag, default: 0] += 1
                if isHere { here[tag, default: 0] += 1 }
            }
        }
        return tags.map { TagUse(tag: $0, hereCount: seriesID == nil ? nil : here[$0.id] ?? 0, allCount: all[$0.id] ?? 0) }
    }

    /// The same with the tags used most first, for the tag row.
    func mostUsedTags(in seriesID: UUID? = nil) -> [TagUse] {
        tagUses(in: seriesID).enumerated().sorted {
            let first = ($0.element.hereCount ?? 0, $0.element.allCount), second = ($1.element.hereCount ?? 0, $1.element.allCount)
            return first == second ? $0.offset < $1.offset : first > second
        }.map(\.element)
    }

    /// Every tag by name, with how many of these puzzles have it.
    func tagShares(of puzzleIDs: Set<UUID>) -> [TagShare] {
        let chosen = puzzles.filter { puzzleIDs.contains($0.id) }
        return tags.map { tag in
            TagShare(tag: tag, count: chosen.count { $0.filing.tagIDs.contains(tag.id) }, total: chosen.count)
        }
    }
}
