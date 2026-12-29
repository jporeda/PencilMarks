// Works out what each action on folders, tags and the Archive changes. Pure
// rules; `PuzzleStore+Organize.swift` saves the result. An action that
// finds nothing to do, for example because the thing is gone, gives an empty change.

import Foundation

// MARK: Folders

extension LibraryContents {
    /// Makes a folder after the last one of its series, and moves puzzles of the series into it.
    func makingFolder(_ id: UUID, named name: String, in seriesID: UUID, with puzzleIDs: Set<UUID>,
                      at now: Date) throws(OrganizeProblem) -> OrganizePlan {
        if let problem = problemWithFolder(named: name, in: seriesID) { throw problem }
        let last = folders(in: seriesID).map(\.position).max() ?? -1
        var change = OrganizeChange()
        change.add(LibraryFolder(id: id, seriesID: seriesID, title: name.trimmed, position: last + 1, createdAt: now))
        for puzzle in puzzles where puzzleIDs.contains(puzzle.id) {
            guard puzzle.seriesID == seriesID else { throw .severalSeries }
            change.edit(puzzle) { $0.folderID = id }
        }
        let moved = change.puzzles.count
        return OrganizePlan(change: change, message: moved == 0 ? "Added the folder \(name.trimmed)."
            : OrganizeWording.moved(count: moved, to: name.trimmed))
    }

    func renamingFolder(_ id: UUID, to name: String) throws(OrganizeProblem) -> OrganizePlan {
        guard let folder = folder(id) else { throw .folderGone }
        if let problem = problemWithFolder(named: name, in: folder.seriesID, replacing: id) { throw problem }
        var change = OrganizeChange()
        change.edit(folder) { $0.title = name.trimmed }
        return OrganizePlan(change: change, message: "Renamed \(folder.title) to \(name.trimmed).")
    }

    /// Puts a series' folders in the order of `ids`. Folders not named
    /// follow in the order they had, and archived ones keep their places.
    func orderingFolders(_ ids: [UUID], in seriesID: UUID) -> OrganizePlan {
        let all = folders(in: seriesID)
        let open = openFolders(in: seriesID)
        var seen: Set<UUID> = []
        let named = ids.compactMap { id in open.first { $0.id == id } }.filter { seen.insert($0.id).inserted }
        var next = (named + open.filter { !seen.contains($0.id) }).makeIterator()
        let ordered = all.compactMap { $0.archivedAt == nil ? next.next() : $0 }
        // The places in use stay in use, so a deleted folder's is free for Undo.
        let isSound = Set(all.map(\.position)).count == all.count
        var change = OrganizeChange()
        for (index, folder) in ordered.enumerated() {
            change.edit(folder) { $0.position = isSound ? all[index].position : index }
        }
        return OrganizePlan(change: change, message: "Changed the order of the folders.")
    }

    /// Moves a folder one or more places among the series' open folders, as far as they go.
    func movingFolder(_ id: UUID, by places: Int) -> OrganizePlan {
        guard let folder = folder(id) else { return OrganizePlan(change: OrganizeChange(), message: "") }
        var ids = openFolders(in: folder.seriesID).map(\.id)
        guard let index = ids.firstIndex(of: id) else { return OrganizePlan(change: OrganizeChange(), message: "") }
        ids.remove(at: index)
        ids.insert(id, at: min(max(index + places, 0), ids.count))
        return orderingFolders(ids, in: folder.seriesID)
    }

    /// Deletes a folder. Its puzzles stay in the series, in no folder.
    func deletingFolder(_ id: UUID) -> OrganizePlan {
        var change = OrganizeChange()
        guard let folder = folder(id) else { return OrganizePlan(change: change, message: "") }
        let own = puzzles.filter { $0.filing.folderID == id }
        for puzzle in own { change.edit(puzzle) { $0.folderID = nil } }
        change.remove(folder)
        let shown = own.count { $0.filing.archivedAt == nil }
        return OrganizePlan(change: change, message: OrganizeWording.deleted(folder: folder.title, puzzles: shown))
    }

    /// Moves puzzles to a folder of their series, or to none.
    func moving(_ puzzleIDs: Set<UUID>, toFolder id: UUID?) throws(OrganizeProblem) -> OrganizePlan {
        let chosen = puzzles.filter { puzzleIDs.contains($0.id) }
        let target = folder(id)
        if id != nil, target == nil { throw .folderGone }
        let owners = Set(chosen.map(\.seriesID))
        guard owners.count <= 1, target == nil || chosen.isEmpty || owners.first == target?.seriesID else { throw .severalSeries }
        var change = OrganizeChange()
        for puzzle in chosen where folder(of: puzzle)?.id != id { change.edit(puzzle) { $0.folderID = id } }
        return OrganizePlan(change: change, message: OrganizeWording.moved(count: change.puzzles.count, to: target?.title))
    }
}

// MARK: Tags

extension LibraryContents {
    /// Makes a tag and puts it on puzzles, if any are given.
    func makingTag(_ id: UUID, named name: String, on puzzleIDs: Set<UUID>, at now: Date) throws(OrganizeProblem) -> OrganizePlan {
        if let problem = problemWithTag(named: name) { throw problem }
        var change = OrganizeChange()
        change.add(LibraryTag(id: id, title: name.trimmed, createdAt: now))
        for puzzle in puzzles where puzzleIDs.contains(puzzle.id) { change.edit(puzzle) { $0.tagIDs.append(id) } }
        let count = change.puzzles.count
        return OrganizePlan(change: change, message: count == 0 ? "Added the tag \(name.trimmed)."
            : OrganizeWording.tagged(name.trimmed, isOn: true, count: count))
    }

    func renamingTag(_ id: UUID, to name: String) throws(OrganizeProblem) -> OrganizePlan {
        guard let tag = tag(id) else { throw .tagGone }
        if let problem = problemWithTag(named: name, replacing: id) { throw problem }
        var change = OrganizeChange()
        change.edit(tag) { $0.title = name.trimmed }
        return OrganizePlan(change: change, message: "Renamed \(tag.title) to \(name.trimmed).")
    }

    /// Deletes a tag and takes it off every puzzle.
    func deletingTag(_ id: UUID) -> OrganizePlan {
        var change = OrganizeChange()
        guard let tag = tag(id) else { return OrganizePlan(change: change, message: "") }
        for puzzle in puzzles { change.edit(puzzle) { $0.tagIDs.removeAll { $0 == id } } }
        change.remove(tag)
        return OrganizePlan(change: change, message: OrganizeWording.deleted(tag: tag.title, puzzles: change.puzzles.count))
    }

    /// Puts a tag on puzzles or takes it off them. Those that are so already stay as they are.
    func settingTag(_ id: UUID, isOn: Bool, for puzzleIDs: Set<UUID>) throws(OrganizeProblem) -> OrganizePlan {
        guard let tag = tag(id) else { throw .tagGone }
        var change = OrganizeChange()
        for puzzle in puzzles where puzzleIDs.contains(puzzle.id) && puzzle.filing.tagIDs.contains(id) != isOn {
            change.edit(puzzle) { filing in
                if isOn { filing.tagIDs.append(id) } else { filing.tagIDs.removeAll { $0 == id } }
            }
        }
        return OrganizePlan(change: change, message: OrganizeWording.tagged(tag.title, isOn: isOn, count: change.puzzles.count))
    }
}

// MARK: Puzzles

extension LibraryContents {
    /// Gives a puzzle another name. Two puzzles may have the same one.
    func renamingPuzzle(_ id: UUID, to name: String) throws(OrganizeProblem) -> OrganizePlan {
        guard let puzzle = puzzles.first(where: { $0.id == id }) else { throw .puzzleGone }
        guard !name.trimmed.isEmpty else { throw .missingPuzzleName }
        var change = OrganizeChange()
        change.rename(puzzle, to: name.trimmed)
        return OrganizePlan(change: change, message: "Renamed \(puzzle.title) to \(name.trimmed).")
    }
}

// MARK: Archive

extension LibraryContents {
    /// Archives what is chosen. Only the things themselves get the date;
    /// what is inside them stays as it is.
    func archiving(_ chosen: LibrarySelection, at now: Date) -> OrganizePlan {
        var change = OrganizeChange()
        for item in series where chosen.series.contains(item.id) && item.archivedAt == nil { change.edit(item) { $0.archivedAt = now } }
        for item in folders where chosen.folders.contains(item.id) && item.archivedAt == nil { change.edit(item) { $0.archivedAt = now } }
        for item in puzzles where chosen.puzzles.contains(item.id) && item.filing.archivedAt == nil {
            change.edit(item) { $0.archivedAt = now }
        }
        return OrganizePlan(change: change, message: archivedMessage(change))
    }

    private func archivedMessage(_ change: OrganizeChange) -> String {
        let count = change.series.count + change.folders.count + change.puzzles.count
        if count == 1, let folder = folder(change.folders.first?.id) {
            return OrganizeWording.archived(folder: folder.title,
                                            puzzles: puzzles(inFolder: folder.id).count { $0.filing.archivedAt == nil })
        }
        if count == 1, let title = series(change.series.first?.id)?.title
            ?? puzzles.first(where: { $0.id == change.puzzles.first?.id })?.title {
            return "\(title) is in the Archive."
        }
        return "\(names(change)) are in the Archive."
    }

    private func names(_ change: OrganizeChange) -> String {
        OrganizeWording.list(OrganizeWording.parts(series: change.series.count, folders: change.folders.count,
                                                   puzzles: change.puzzles.count))
    }

    /// Brings back what is chosen. A puzzle whose folder is gone, or stays
    /// archived, comes back in no folder.
    func bringingBack(_ chosen: LibrarySelection) -> OrganizePlan {
        var change = OrganizeChange()
        var words: [String] = []
        for item in series where chosen.series.contains(item.id) && item.archivedAt != nil {
            change.edit(item) { $0.archivedAt = nil }
            words.append(backText(item))
        }
        for item in folders where chosen.folders.contains(item.id) && item.archivedAt != nil {
            change.edit(item) { $0.archivedAt = nil }
            words.append(backText(item))
        }
        for item in puzzles where chosen.puzzles.contains(item.id) && item.filing.archivedAt != nil {
            let keepsFolder = folder(of: item).map { $0.archivedAt == nil || chosen.folders.contains($0.id) } ?? false
            change.edit(item) { filing in
                filing.archivedAt = nil
                if !keepsFolder { filing.folderID = nil }
            }
            words.append(backText(item))
        }
        return OrganizePlan(change: change, message: words.count == 1 ? words[0] + "." : "Brought back \(names(change)).")
    }

    /// Where a series is once it is brought back, in words.
    func backText(_ series: LibrarySeries) -> String { "Back on the home screen" }

    func backText(_ folder: LibraryFolder) -> String {
        series(folder.seriesID).map { "Back in \($0.title)" } ?? "Back"
    }

    /// The same for a puzzle: "Back in Manor, Chapter One". Says so when its folder is gone or archived.
    func backText(_ puzzle: LibraryPuzzle) -> String {
        guard let series = series(puzzle.seriesID) else { return "Back on the home screen" }
        guard puzzle.filing.folderID != nil else { return "Back in \(series.title)" }
        let folder = folder(of: puzzle).flatMap { $0.archivedAt == nil ? $0.title : nil }
        return "Back in \(series.title), \(folder ?? OrganizeWording.notInAFolder)"
    }
}
