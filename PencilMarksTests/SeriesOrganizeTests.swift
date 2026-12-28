// Tests the rules behind the series page's folders, tags and Select, and
// lays out their rows and boxes to check that they wrap and keep one size.

import SwiftData
import SwiftUI
import Testing
import UIKit
@testable import PencilMarks

@MainActor
struct SeriesOrganizeTests {
    private static let longName = "Wwwwwwwwwwwwwwwwwwww"

    // MARK: Rules

    @Test func idsAreKeptAsText() {
        let ids: Set<UUID> = [UUID(), UUID(), UUID()]
        #expect(IDSet(rawValue: IDSet(ids).rawValue)?.ids == ids)
        #expect(IDSet(rawValue: "")?.ids == [])
        #expect(IDSet(rawValue: "nonsense,\(UUID())")?.ids.count == 1, "what can't be read is left out")
    }

    @Test func aFoldersCircleTakesAllItsPuzzlesOrNone() {
        let ids = [UUID(), UUID(), UUID()], other = UUID()
        #expect(PuzzleTicks.mark(of: ids, in: [other]) == .none)
        #expect(PuzzleTicks.mark(of: ids, in: [ids[0], other]) == .some)
        #expect(PuzzleTicks.mark(of: ids, in: Set(ids)) == .all)
        #expect(PuzzleTicks.mark(of: [], in: [other]) == .none, "an empty folder is never ticked")
        #expect(PuzzleTicks.toggling(ids, in: [ids[0], other]) == Set(ids + [other]))
        #expect(PuzzleTicks.toggling(ids, in: Set(ids + [other])) == [other])
        #expect(PuzzleTicks.detail(of: ids, in: [ids[1]]) == "3 puzzles, 1 selected")
        #expect(PuzzleTicks.detail(of: ids, in: []) == "3 puzzles")
    }

    @Test func manyFoldersShowOnlyTheLikelyOnesAndNeverReorder() throws {
        let manor = LibrarySeries(id: UUID(), title: "Manor")
        let folders = (0..<12).map { LibraryFolder(id: UUID(), seriesID: manor.id, title: "F\($0)", position: $0) }
        let puzzles = (0..<12).map { index in
            LibraryPuzzle(id: UUID(), title: "P", updatedAt: Date(timeIntervalSince1970: Double(index)), seriesID: manor.id,
                          filing: PuzzleFiling(folderID: folders[index].id))
        }
        let library = LibraryContents(series: [manor], folders: folders, puzzles: puzzles)
        let kept = FolderChoices.kept(in: library, seriesID: manor.id, current: folders[2].id)
        func titles(_ current: Int?) -> [String] {
            FolderChoices(library, in: manor.id, current: current.map { folders[$0].id }, kept: kept).folders.map(\.title)
        }
        #expect(titles(2) == ["F2", "F11", "F10", "F9"])
        #expect(titles(10) == ["F2", "F11", "F10", "F9"], "the same places after moving")
        #expect(titles(5) == ["F2", "F11", "F10", "F9", "F5"], "one chosen from the whole list is added")
        #expect(FolderChoices(library, in: manor.id, current: nil, kept: kept).hiddenCount == 12)

        let few = LibraryContents(series: [manor], folders: Array(folders.prefix(6)), puzzles: puzzles)
        let all = FolderChoices(few, in: manor.id, current: nil, kept: [])
        #expect(all.folders.count == 6 && all.hiddenCount == nil)
    }

    @Test func theTagRowKeepsItsOrderWhileItShows() throws {
        let library = try OrganizedLibrary()
        let contents = try library.saved()
        let order = TagRowOrder.make(contents, in: library.manor.id, chosen: [])
        #expect(order == [library.hard, library.cozy], "used most first")
        #expect(TagRowOrder.make(contents, in: library.manor.id, chosen: [library.cozy]) == [library.cozy, library.hard])
        try library.store.makeTag(named: "Able")
        try library.store.deleteTag(library.hard)
        #expect(TagRowOrder.shown(order, in: try library.saved()).map(\.title) == ["Cozy", "Able"], "a new one goes last")
    }

    @Test func datesLeaveOutThisYear() throws {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try #require(TimeZone(identifier: "UTC"))
        let date = Date(timeIntervalSince1970: 1_798_319_520) // Dec 26, 2026, 9:12 PM
        let locale = Locale(identifier: "en_US")
        let this = PuzzleDate.text(date, now: date, calendar: calendar, locale: locale)
        #expect(this.contains("Dec 26") && this.contains("9:12") && !this.contains("2026"), "\(this)")
        #expect(PuzzleDate.text(date, now: date + 30 * 86400, calendar: calendar, locale: locale).contains("2026"))
    }

    @Test func onlyPuzzlesOfOneSeriesCanBeMoved() throws {
        let library = try OrganizedLibrary()
        let contents = try library.saved()
        #expect(SelectionBar.commonSeries(of: library.ids(1, 4), in: contents) == library.manor.id)
        #expect(SelectionBar.commonSeries(of: library.ids(1).union([library.alone.id]), in: contents) == nil)
        #expect(SelectionBar.commonSeries(of: [library.alone.id], in: contents) == nil)
    }

    @Test func theNameBoxChecksAndSaves() throws {
        let library = try OrganizedLibrary()
        let contents = try library.saved()
        let new = NameBoxRequest(kind: .newFolder(series: library.manor.id, with: library.ids(4)))
        #expect(new.problem(with: "one", in: contents)?.errorDescription == "Manor already has a folder called One.")
        #expect(new.problem(with: " ", in: contents) == .missingFolderName)
        let made = try #require(try new.save("Three", to: library.store))
        let id = try #require(made.change.folders.first?.id)
        #expect(try library.saved().puzzles(inFolder: id).map(\.id) == Array(library.ids(4)), "the Undo names the folder made")

        let rename = NameBoxRequest(kind: .renameTag(library.hard))
        #expect(rename.startingText(in: contents) == "Hard")
        #expect(rename.problem(with: "hard", in: contents) == nil, "its own name is free")
        #expect(rename.problem(with: "Cozy", in: contents) == .tagNameTaken("Cozy"))
        #expect(try rename.save("Hard", to: library.store) == nil, "nothing changed")
    }

    @Test func aLongFolderNameIsNotRepeated() {
        #expect(SeriesPuzzleSections.newPuzzleTitle(in: Self.longName) == "New Puzzle in \(Self.longName)")
        #expect(SeriesPuzzleSections.newPuzzleTitle(in: Self.longName + "x") == "New Puzzle in this Folder")
    }

    // MARK: Sizes

    private func height(of view: some View, width: CGFloat = 320, size: DynamicTypeSize = .accessibility5) -> CGFloat {
        let host = UIHostingController(rootView: view.dynamicTypeSize(size))
        return host.sizeThatFits(in: CGSize(width: width, height: CGFloat.greatestFiniteMagnitude)).height
    }

    @Test(arguments: [DynamicTypeSize.large, .xxxLarge, .accessibility5])
    func aBubbleIsAsLargeChosenAsNot(_ size: DynamicTypeSize) {
        func bubble(_ mark: Bubble.Mark) -> CGSize {
            UIHostingController(rootView: Bubble(title: "With Ash", mark: mark) {}.fixedSize().dynamicTypeSize(size))
                .sizeThatFits(in: CGSize(width: 1000, height: 1000))
        }
        #expect(bubble(.none) == bubble(.all))
        #expect(bubble(.none) == bubble(.some))
    }

    @Test func aLongNameWrapsInEveryRow() {
        func puzzle(_ title: String) -> some View {
            OrganizedPuzzleRow(item: PuzzleListItem(puzzle: LibraryPuzzle(id: UUID(), title: title, summary: "S"), tagTitles: []),
                               secondLine: "S", onOpen: {}, onMore: {})
        }
        func folder(_ title: String) -> some View {
            FolderRow(group: FolderGroup(folder: LibraryFolder(id: UUID(), seriesID: UUID(), title: title, position: 0), puzzles: PuzzleGroup([])),
                      isOpen: false, ticked: nil, onToggle: {}, onTick: {}, perform: { _ in })
        }
        func bubble(_ title: String) -> some View { FlowLayout { Bubble(title: title) {} } }
        for size in [DynamicTypeSize.xxxLarge, .accessibility5] {
            // At least one more line of the smallest text used, and never less than whole.
            #expect(height(of: puzzle(Self.longName), size: size) > height(of: puzzle("W"), size: size) + 20, "puzzle")
            #expect(height(of: folder(Self.longName), size: size) > height(of: folder("W"), size: size) + 20, "folder")
            #expect(height(of: bubble(Self.longName), size: size) > height(of: bubble("W"), size: size) + 15, "bubble")
        }
    }
}
