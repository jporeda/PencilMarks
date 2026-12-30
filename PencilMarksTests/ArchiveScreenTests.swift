// The Archive's rows while the page is open, the ways between the pages,
// and that nothing changes height: Bring Back, and the Undo bar.

import Foundation
import SwiftUI
import Testing
import UIKit
@testable import PencilMarks

@MainActor
struct ArchiveScreenTests {
    @Test func aRowBroughtBackStaysInItsPlace() throws {
        let library = try OrganizedLibrary(), store = library.store
        for number in 1...3 { try store.archive(.init(puzzles: library.ids(number)), at: Date(timeIntervalSince1970: Double(number))) }
        var list = ArchiveList(try library.saved())
        let before = list.puzzles.map(\.id)
        #expect(list.puzzles.map(\.entry.title) == ["Manor 3", "Manor 2", "Manor 1"])

        let undo = try #require(try store.bringBack(list.puzzles[1].selection))
        list.follow(try library.saved())
        #expect(list.puzzles.map(\.id) == before)
        #expect(list.puzzles.map(\.isBack) == [false, true, false])
        #expect(list.puzzles[1].entry.backText == "Back in Manor, One")
        #expect(list.archivedIDs == [before[0], before[2]], "it can't be selected")

        try store.undo(undo)
        list.follow(try library.saved())
        #expect(list.puzzles.map(\.isBack) == [false, false, false])
        #expect(list.puzzles.map(\.id) == before)

        try store.deleteForever(list.selection(of: [before[0]]))
        list.follow(try library.saved())
        #expect(list.puzzles.map(\.id) == Array(before.dropFirst()))
        try store.archive(.init(puzzles: library.ids(4)))
        list.follow(try library.saved())
        #expect(list.puzzles.map(\.entry.title) == ["Manor 4", "Manor 2", "Manor 1"], "a new one goes first")
    }

    @Test func whatIsInsideAnArchivedSeriesShowsOnlyWhileTheSeriesIsBack() throws {
        let library = try OrganizedLibrary(), store = library.store
        try store.archive(.init(folders: [library.one]))
        try store.archive(.init(series: [library.manor.id]))
        var list = ArchiveList(try library.saved())
        #expect(list.folders.isEmpty)
        let undo = try #require(try store.bringBack(.init(series: [library.manor.id])))
        list.follow(try library.saved())
        #expect(list.series.map(\.isBack) == [true])
        #expect(list.folders.map(\.entry.title) == ["One"])
        try store.undo(undo)
        list.follow(try library.saved())
        #expect(list.series.map(\.isBack) == [false])
        #expect(list.folders.isEmpty)
    }

    // MARK: Heights

    private func height(of view: some View, _ size: DynamicTypeSize, width: CGFloat = 320) -> CGFloat {
        let host = UIHostingController(rootView: view.dynamicTypeSize(size))
        return host.sizeThatFits(in: CGSize(width: width, height: CGFloat.greatestFiniteMagnitude)).height
    }

    @Test(arguments: [DynamicTypeSize.large, .xxxLarge, .accessibility5])
    func bringBackNeverChangesTheHeightOfARow(size: DynamicTypeSize) {
        let texts = [("Not in a series", "Back on the home screen"),
                     ("From Alexandra Montgomery, Lantern Nights", "Back in Alexandra Montgomery, Not in a Folder"),
                     ("From Manor, 6 puzzles", "Back in Manor")]
        for (detail, back) in texts {
            func row(isBack: Bool, detail: String, back: String, canUndo: Bool = true) -> ArchiveRow {
                let entry = ArchiveEntry(id: UUID(), kind: .puzzle, title: "Wwwwwwwwwwwwwwwwwwww", detail: detail,
                                         backText: back, seriesID: nil, archivedAt: .distantPast)
                return ArchiveRow(item: ArchiveRowItem(entry: entry, isBack: isBack), canUndo: canUndo, isSelected: nil,
                                  onOpen: {}, onBringBack: {}, onUndo: {}, onDelete: {})
            }
            let before = height(of: row(isBack: false, detail: detail, back: back), size)
            #expect(before == height(of: row(isBack: true, detail: detail, back: back), size))
            #expect(before == height(of: row(isBack: true, detail: detail, back: back, canUndo: false), size))
            // Each text has the room it needs, whichever shows.
            for text in [detail, back] {
                #expect(before >= height(of: row(isBack: false, detail: text, back: text), size))
            }
        }
    }

    @Test func theUndoBarWrapsItsWords() {
        let short = height(of: UndoBar(message: "Manor is in the Archive.", onUndo: {}), .large)
        let long = height(of: UndoBar(message: "Deleted the folder Wwwwwwwwwwwwwwwwwwww. Its 8 puzzles are now in “Not in a Folder”.",
                                      onUndo: {}), .large)
        #expect(short == UndoBarSize.least)
        #expect(long > short)
    }

    @Test(arguments: [DynamicTypeSize.large, .accessibility5])
    func aLongNameWrapsInAResult(size: DynamicTypeSize) {
        func row(_ name: String) -> SearchPuzzleRow {
            SearchPuzzleRow(result: SearchResult(id: UUID(), title: MarkedText(plain: name), place: name, isArchived: false),
                            isSelected: nil, onOpen: {}, onMore: {})
        }
        #expect(height(of: row("Wwwwwwwwwwwwwwwwwwww"), size) > height(of: row("W"), size) * 1.2)
    }

    // MARK: Ways

    @Test func placesBecomePagesAndLeavingASeriesDropsWhatWasAboutIt() {
        let series = UUID(), other = UUID(), folder = UUID(), puzzle = UUID(), clue = UUID()
        #expect(RootRoute(.series(series, folder: folder)) == .series(series, folder: folder))
        #expect(RootRoute(.puzzle(puzzle, clue: clue, notes: false)) == .puzzle(puzzle, clue: clue))
        #expect(RootRoute.puzzle(onScreenOf: [.search(series: nil), .puzzle(puzzle, clue: clue)]) == puzzle,
                "a puzzle opened from Search opens again after iOS closes the app")
        #expect(RootRoute.path([.archive, .series(series, folder: folder)], afterDeletingSeries: series) == [.archive])
        #expect(RootRoute.path([.series(series), .search(series: series), .series(series)], afterDeletingSeries: series).isEmpty,
                "nothing leads back to the series")
        #expect(RootRoute.path([.search(series: nil), .series(other)], afterDeletingSeries: series).count == 2)
    }

    @Test func searchKeepsItsWordsAsData() throws {
        var memory = SearchMemory(seriesID: UUID(), text: "lantern")
        memory.tagIDs = [UUID(), UUID()]
        memory.selected = [UUID()]
        #expect(try JSONDecoder().decode(SearchMemory.self, from: JSONEncoder().encode(memory)) == memory)
        #expect(memory.query.tagIDs.count == 2)
        #expect(memory.query == memory.query)
    }
}
