// Folders, tags, the Archive and Undo. The rules are in
// `Core/OrganizeActions.swift`; here each action is saved in one step, or not at all.

import Foundation
import SwiftData

/// Something just made, with what takes it back.
struct Made: Hashable, Sendable {
    let id: UUID
    let undo: OrganizeUndo
}

/// Each action answers with its `OrganizeUndo`, or nil when there was
/// nothing to change, for example because the thing is gone. None of them
/// changes a puzzle's `updatedAt`.
extension PuzzleStore {
    /// Everything in the store as plain values.
    func libraryContents() throws -> LibraryContents { try LibraryRecords(in: context).contents }

    // MARK: Folders

    /// Makes a folder after the last one of a series, with puzzles of that series in it if any are given.
    @discardableResult
    func makeFolder(named name: String, in seriesID: UUID, with puzzleIDs: Set<UUID> = []) throws -> Made {
        let id = UUID()
        let undo = try perform { try $0.makingFolder(id, named: name, in: seriesID, with: puzzleIDs, at: Date()) }
        guard let undo else { throw OrganizeProblem.seriesGone }
        return Made(id: id, undo: undo)
    }

    @discardableResult
    func renameFolder(_ id: UUID, to name: String) throws -> OrganizeUndo? {
        try perform { try $0.renamingFolder(id, to: name) }
    }

    /// Puts the folders of a series in this order.
    @discardableResult
    func orderFolders(_ ids: [UUID], in seriesID: UUID) throws -> OrganizeUndo? {
        try perform { $0.orderingFolders(ids, in: seriesID) }
    }

    /// Moves a folder up (-1) or down (1).
    @discardableResult
    func moveFolder(_ id: UUID, by places: Int) throws -> OrganizeUndo? {
        try perform { $0.movingFolder(id, by: places) }
    }

    /// Deletes a folder. Its puzzles stay, in no folder.
    @discardableResult
    func deleteFolder(_ id: UUID) throws -> OrganizeUndo? {
        try perform { $0.deletingFolder(id) }
    }

    /// Moves puzzles of one series to a folder of it, or to none.
    @discardableResult
    func movePuzzles(_ ids: Set<UUID>, toFolder folderID: UUID?) throws -> OrganizeUndo? {
        try perform { try $0.moving(ids, toFolder: folderID) }
    }

    // MARK: Tags

    /// Makes a tag, on puzzles if any are given.
    @discardableResult
    func makeTag(named name: String, on puzzleIDs: Set<UUID> = []) throws -> Made {
        let id = UUID()
        let undo = try perform { try $0.makingTag(id, named: name, on: puzzleIDs, at: Date()) }
        guard let undo else { throw OrganizeProblem.tagGone }
        return Made(id: id, undo: undo)
    }

    @discardableResult
    func renameTag(_ id: UUID, to name: String) throws -> OrganizeUndo? {
        try perform { try $0.renamingTag(id, to: name) }
    }

    /// Deletes a tag and takes it off every puzzle.
    @discardableResult
    func deleteTag(_ id: UUID) throws -> OrganizeUndo? {
        try perform { $0.deletingTag(id) }
    }

    /// Puts a tag on puzzles, or takes it off them.
    @discardableResult
    func setTag(_ id: UUID, isOn: Bool, for puzzleIDs: Set<UUID>) throws -> OrganizeUndo? {
        try perform { try $0.settingTag(id, isOn: isOn, for: puzzleIDs) }
    }

    // MARK: Puzzles

    /// Renames a puzzle. It doesn't count as working on it, so its date stays.
    @discardableResult
    func renamePuzzle(_ id: UUID, to name: String) throws -> OrganizeUndo? {
        try perform { try $0.renamingPuzzle(id, to: name) }
    }

    // MARK: Archive

    /// Archives series, folders and puzzles. What is inside them comes back as it was with them.
    @discardableResult
    func archive(_ chosen: LibrarySelection, at now: Date = Date()) throws -> OrganizeUndo? {
        try perform { $0.archiving(chosen, at: now) }
    }

    /// Brings back what is archived. The Undo's message says where to.
    @discardableResult
    func bringBack(_ chosen: LibrarySelection) throws -> OrganizeUndo? {
        try perform { $0.bringingBack(chosen) }
    }

    // MARK: Undo

    /// Puts back exactly what was there before an action. When that is not
    /// possible any more, throws an `OrganizeProblem` that says why and changes nothing.
    func undo(_ undo: OrganizeUndo) throws {
        let records = try LibraryRecords(in: context)
        if let problem = undo.change.problem(in: records.contents) {
            throw problem == .changedSince ? problem : .cannotUndo(problem)
        }
        write(undo.change, to: records)
        try saveOrRollBack()
    }

    // MARK: Saving

    private func perform(_ plan: (LibraryContents) throws -> OrganizePlan) throws -> OrganizeUndo? {
        let records = try LibraryRecords(in: context)
        let plan = try plan(records.contents)
        guard !plan.change.isEmpty else { return nil }
        write(plan.change, to: records)
        try saveOrRollBack()
        return OrganizeUndo(message: plan.message, change: plan.change.reversed)
    }

    /// Does what a change says, without saving. The records must be as the change expects them.
    private func write(_ change: OrganizeChange, to records: LibraryRecords) {
        let series = Dictionary(records.series.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        for step in change.series {
            if let after = step.after { series[step.id]?.archivedAt = after.archivedAt }
        }
        let puzzles = Dictionary(records.puzzles.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        for step in change.puzzles {
            guard let record = puzzles[step.id], let after = step.after else { continue }
            record.folderID = after.folderID
            record.tagIDs = after.tagIDs
            record.archivedAt = after.archivedAt
        }
        for step in change.puzzleNames {
            if let after = step.after { puzzles[step.id]?.title = after }
        }
        let folders = Dictionary(records.folders.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        for step in change.folders {
            switch (folders[step.id], step.after) {
            case (let record?, let after?):
                record.title = after.title
                record.position = after.position
                record.archivedAt = after.archivedAt
            case (let record?, nil): context.delete(record)
            case (nil, let after?): context.insert(FolderRecord(after))
            case (nil, nil): break
            }
        }
        let tags = Dictionary(records.tags.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        for step in change.tags {
            switch (tags[step.id], step.after) {
            case (let record?, let after?): record.title = after.title
            case (let record?, nil): context.delete(record)
            case (nil, let after?): context.insert(TagRecord(after))
            case (nil, nil): break
            }
        }
    }

    /// A folder of this series that is not archived, or nil.
    func openFolder(withID id: UUID, in series: SeriesRecord?) throws -> FolderRecord? {
        guard let owner = series?.id else { return nil }
        return try context.fetch(FetchDescriptor<FolderRecord>())
            .first { $0.id == id && $0.seriesID == owner && $0.archivedAt == nil }
    }
}
