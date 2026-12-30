// Tests what a series' page, the Archive and the tag lists show, and the
// questions before deleting, on plain values.

import Foundation
import Testing
@testable import PencilMarks

struct SeriesPageTests {
    private static let manor = LibrarySeries(id: UUID(), title: "Manor")
    private static let one = LibraryFolder(id: UUID(), seriesID: manor.id, title: "One", position: 4)
    private static let two = LibraryFolder(id: UUID(), seriesID: manor.id, title: "Two", position: 2)
    private static let hard = LibraryTag(id: UUID(), title: "Hard")
    private static let cozy = LibraryTag(id: UUID(), title: "Cozy")
    private static let day = Date(timeIntervalSince1970: 1_000_000)

    /// A puzzle last worked on `worked` days after `day` and made `made` days after it.
    private static func puzzle(_ number: Int, worked: Int, made: Int, finished: Bool = false, in folder: LibraryFolder? = nil,
                               tags: [LibraryTag] = [], archived: Bool = false) -> LibraryPuzzle {
        LibraryPuzzle(id: UUID(), title: "Manor \(number)", createdAt: day + Double(made) * 86400, updatedAt: day + Double(worked) * 86400,
                      isFinished: finished, seriesID: manor.id,
                      filing: PuzzleFiling(folderID: folder?.id, tagIDs: tags.map(\.id), archivedAt: archived ? day : nil))
    }

    private static let puzzles = [
        puzzle(87, worked: 5, made: 1, in: one, tags: [hard, cozy]), puzzle(9, worked: 6, made: 2, finished: true, in: one, tags: [hard]),
        puzzle(10, worked: 9, made: 3, in: one), puzzle(1, worked: 10, made: 4, finished: true, tags: [hard, cozy]), puzzle(2, worked: 7, made: 5),
        puzzle(3, worked: 11, made: 6, archived: true)
    ]
    private static let library = LibraryContents(series: [manor], folders: [one, two], puzzles: puzzles, tags: [hard, cozy])

    private func outline(_ choices: SeriesPageChoices = .init(), in library: LibraryContents = Self.library) -> [String]? {
        SeriesPage(of: Self.manor.id, in: library, choices: choices)?.outline
    }

    @Test func foldersKeepTheirOrderAndPuzzlesAreSortedInside() {
        #expect(outline() == ["Two: ", "One: Manor 10, Manor 87, Manor 9", "Loose: Manor 2, Manor 1"])
        #expect(outline(.init(sort: .name)) == ["Two: ", "One: Manor 10, Manor 87, Manor 9", "Loose: Manor 2, Manor 1"])
        #expect(outline(.init(sort: .dateMade)) == ["Two: ", "One: Manor 10, Manor 87, Manor 9", "Loose: Manor 2, Manor 1"])
    }

    @Test func withoutFoldersNameAndDateGiveOneList() {
        #expect(outline(.init(showsFolders: false)) == ["In Progress: Manor 10, Manor 2, Manor 87", "Finished: Manor 1, Manor 9"])
        #expect(outline(.init(sort: .name, showsFolders: false)) == ["5 puzzles", "Manor 1, Manor 2, Manor 9, Manor 10, Manor 87"])
        #expect(outline(.init(sort: .dateMade, showsFolders: false)) == ["5 puzzles", "Manor 2, Manor 1, Manor 10, Manor 9, Manor 87"])
        let plain = LibraryContents(series: [Self.manor], puzzles: Self.puzzles)
        #expect(outline(.init(sort: .name), in: plain) == ["In Progress: Manor 2, Manor 10, Manor 87", "Finished: Manor 1, Manor 9"],
                "their folders are gone, so they are in none")
    }

    @Test func tagsGiveOneListOfThePuzzlesThatHaveThemAll() {
        #expect(outline(.init(tagIDs: [Self.hard.id])) == ["3 puzzles tagged Hard", "Manor 1, Manor 9, Manor 87"])
        #expect(outline(.init(sort: .name, tagIDs: [Self.hard.id, Self.cozy.id])) == ["2 puzzles tagged Hard and Cozy", "Manor 1, Manor 87"])
        #expect(outline(.init(tagIDs: [UUID()]))?.count == 3, "a tag that is gone is not asked for")
        let page = SeriesPage(of: Self.manor.id, in: Self.library, choices: .init(tagIDs: [Self.cozy.id]))
        #expect(page?.puzzleIDs == [Self.puzzles[3].id, Self.puzzles[0].id], "Select All takes only what the tags show")
        let none = LibraryContents(series: [Self.manor], puzzles: Self.puzzles, tags: [Self.hard, Self.cozy, .init(id: Self.one.id, title: "Rainy")])
        #expect(outline(.init(tagIDs: [Self.one.id]), in: none) == ["No puzzle tagged Rainy", ""])
    }

    @Test func thePageSaysWhatToContinueAndCounts() throws {
        let page = try #require(SeriesPage(of: Self.manor.id, in: Self.library))
        #expect(page.continuing?.puzzle.title == "Manor 10" && page.continuing?.folderTitle == "One")
        #expect(page.puzzleCount == 5 && Set(page.puzzleIDs).count == 5, "the archived one is left out")
        guard case .folders(let groups, let loose) = page.layout else { Issue.record("no folders"); return }
        #expect(groups.map(\.detail) == ["No puzzles yet", "3 puzzles, 2 in progress"])
        #expect(loose.inProgress.first?.tagTitles == [] && loose.finished.first?.tagTitles == ["Hard", "Cozy"])
        #expect(OrganizeWording.folderDetail(count: 8, inProgress: 0) == "8 puzzles, all finished")
        #expect(SeriesPage(of: UUID(), in: Self.library) == nil)
    }

    @Test func anArchivedFolderShowsOnlyWhenAskedForAndAnArchivedSeriesShowsItsPuzzles() {
        var away = Self.one
        away.archivedAt = Self.day
        var gone = Self.manor
        gone.archivedAt = Self.day
        let library = LibraryContents(series: [gone], folders: [away, Self.two], puzzles: Self.puzzles)
        #expect(outline(in: library) == ["Two: ", "Loose: Manor 2, Manor 1"])
        #expect(outline(.init(archivedFolderID: away.id), in: library)?.count == 3)
    }

    @Test func theFoldersLastWorkedIn() {
        #expect(Self.library.recentFolders(in: Self.manor.id).map(\.title) == ["One", "Two"])
        #expect(Self.library.recentFolders(in: Self.manor.id, limit: 1, except: Self.one.id).map(\.title) == ["Two"])
    }

    // MARK: Tags

    @Test func tagCountsAndShares() {
        let uses = Self.library.mostUsedTags(in: Self.manor.id)
        #expect(uses.map(\.tag.title) == ["Hard", "Cozy"] && uses.map(\.detail) == ["3 here, 3 in all", "2 here, 2 in all"])
        #expect(Self.library.tagUses().map(\.detail) == ["2 puzzles", "3 puzzles"], "by name")
        #expect(LibraryContents(tags: [Self.hard]).tagUses().map(\.detail) == ["Not used"])
        let shares = Self.library.tagShares(of: Set(Self.puzzles.prefix(2).map(\.id)))
        #expect(shares.compactMap(\.sentence) == ["Cozy is on 1 of 2.", "Hard is on all 2."])
        #expect(shares.map(\.state) == [.some, .all])
    }

    // MARK: The Archive

    @Test func theArchiveListsTheOutermostNewestFirst() {
        let away = LibrarySeries(id: UUID(), title: "Farm", archivedAt: Self.day)
        let barn = LibraryFolder(id: UUID(), seriesID: away.id, title: "Barn", position: 0, archivedAt: Self.day)
        var later = Self.one
        later.archivedAt = Self.day + 1
        var latest = Self.two
        latest.archivedAt = Self.day + 2
        let cow = LibraryPuzzle(id: UUID(), title: "Cow", seriesID: away.id, filing: .init(folderID: barn.id, archivedAt: Self.day))
        let alone = LibraryPuzzle(id: UUID(), title: "Alone", filing: .init(archivedAt: Self.day + 5))
        let page = ArchivePage(LibraryContents(series: [Self.manor, away], folders: [barn, later, latest], puzzles: Self.puzzles + [cow, alone]))
        #expect(page.series.map(\.detail) == ["1 puzzle, 1 folder"])
        #expect(page.folders.map(\.title) == ["Two", "One"])
        #expect(page.folders.map(\.detail) == ["From Manor, 0 puzzles", "From Manor, 3 puzzles"])
        #expect(page.puzzles.map(\.title) == ["Alone", "Manor 3"])
        #expect(page.puzzles.map(\.detail) == ["Not in a series", "From Manor"])
        #expect(page.puzzles.map(\.backText) == ["Back on the home screen", "Back in Manor"])
        #expect(page.summary == "1 series, 2 folders, 2 puzzles")
        #expect(ArchivePage(LibraryContents()).summary == "Nothing archived")
    }

    // MARK: Questions

    @Test func theQuestionsBeforeDeleting() {
        func ask(_ chosen: LibrarySelection, _ library: LibraryContents = Self.library, categories: Int = 0) -> DeleteQuestion? {
            DeleteQuestion(about: chosen, in: library, categoryCount: categories)
        }
        let one = ask(.init(puzzles: [Self.puzzles[0].id]))
        #expect(one?.title == "Delete “Manor 87”?" && one?.offersArchive == true)
        #expect(one?.text == "This deletes the puzzle and all your work on it. You can't undo this.\nArchive puts it away and keeps everything.")
        let several = ask(.init(puzzles: Set(Self.puzzles.prefix(3).map(\.id))))
        #expect(several?.title == "Delete 3 puzzles?")
        #expect(several?.text == "This deletes them and all your work on them. You can't undo this.\nArchive puts them away and keeps everything.")
        let archived = ask(.init(puzzles: [Self.puzzles[5].id]))
        #expect(archived?.offersArchive == false && archived?.text == "This deletes the puzzle and all your work on it. You can't undo this.")

        var away = Self.one
        away.archivedAt = Self.day
        let library = LibraryContents(series: [Self.manor], folders: [away], puzzles: Self.puzzles, tags: [Self.hard])
        #expect(ask(.init(folders: [away.id]), library)?.text
            == "This deletes the folder, its 3 puzzles and your work on them. Your tags stay. You can't undo this.")
        let mixed = ask(.init(folders: [away.id], puzzles: [Self.puzzles[5].id]), library)
        #expect(mixed?.title == "Delete 1 folder and 1 puzzle?")
        #expect(mixed?.text == "This deletes them, the 3 puzzles in them and all your work on them. Your tags stay. You can't undo this.")

        let empty = LibraryContents(series: [Self.manor])
        #expect(ask(.init(series: [Self.manor.id]), empty, categories: 1)?.text
            == "This deletes the series and its 1 category. You can't undo this.\nArchive puts it away and keeps everything.")
        #expect(ask(.init(series: [UUID()])) == nil)
    }
}
