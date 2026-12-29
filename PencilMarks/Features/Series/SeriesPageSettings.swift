// How the person left a series' page: its sorting, which folders are open
// and what is ticked. Kept on this device, for each series.

import SwiftUI

/// Some ids as one text, the only form the app's storage keeps them in.
struct IDSet: RawRepresentable, Equatable {
    var ids: Set<UUID> = []

    init(_ ids: Set<UUID> = []) { self.ids = ids }

    init?(rawValue: String) {
        ids = Set(rawValue.split(separator: ",").compactMap { UUID(uuidString: String($0)) })
    }

    // In one order, so the same ids are the same text.
    var rawValue: String { ids.map(\.uuidString).sorted().joined(separator: ",") }

    mutating func toggle(_ id: UUID) { ids.formSymmetricDifference([id]) }
}

/// The choices for one series' page.
struct SeriesPageSettings: DynamicProperty {
    @AppStorage var sort: PuzzleSort
    @AppStorage var showsFolders: Bool
    @AppStorage var openFolders: IDSet
    /// The folders whose folded finished puzzles are shown.
    @AppStorage var openFinished: IDSet
    /// The same for the puzzles in no folder.
    @AppStorage var showsFinished: Bool
    /// Selecting outlives the app being closed by the system, unlike the choices of one visit.
    @SceneStorage var isSelecting: Bool
    @SceneStorage var ticked: IDSet

    init(seriesID: UUID) {
        _sort = AppStorage(wrappedValue: .lastWorkedOn, SavedSetting.puzzleSort(series: seriesID))
        _showsFolders = AppStorage(wrappedValue: true, SavedSetting.showsFolders(series: seriesID))
        _openFolders = AppStorage(wrappedValue: IDSet(), SavedSetting.openFolders(series: seriesID))
        _openFinished = AppStorage(wrappedValue: IDSet(), SavedSetting.openFinished(series: seriesID))
        _showsFinished = AppStorage(wrappedValue: false, SavedSetting.showsFinished(series: seriesID))
        _isSelecting = SceneStorage(wrappedValue: false, SavedSetting.isSelecting(series: seriesID))
        _ticked = SceneStorage(wrappedValue: IDSet(), SavedSetting.ticked(series: seriesID))
    }
}

/// Ticking puzzles and whole folders. Plain rules, no views.
enum PuzzleTicks {
    /// Whether all, some or none of these puzzles are ticked. None for an empty folder.
    static func mark(of ids: [UUID], in ticked: Set<UUID>) -> SelectionMark {
        let count = ids.count(where: ticked.contains)
        return count == 0 ? .none : count == ids.count ? .all : .some
    }

    /// A folder's circle: ticks all its puzzles, or none when all are ticked already.
    static func toggling(_ ids: [UUID], in ticked: Set<UUID>) -> Set<UUID> {
        mark(of: ids, in: ticked) == .all ? ticked.subtracting(ids) : ticked.union(ids)
    }

    /// "4 puzzles, 2 selected"; without the second part when none is.
    static func detail(of ids: [UUID], in ticked: Set<UUID>) -> String {
        guard !ids.isEmpty else { return "No puzzles yet" }
        let count = ids.count(where: ticked.contains)
        return OrganizeWording.count(ids.count, "puzzle") + (count == 0 ? "" : ", \(count) selected")
    }
}
