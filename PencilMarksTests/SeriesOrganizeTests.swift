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
        var order = KeptTagOrder()
        order.follow(contents.mostUsedTags(in: library.manor.id).map(\.tag))
        #expect(order.ids == [library.hard, library.cozy], "used most first")
        for name in ["Zoo", "Able"] {
            try library.store.makeTag(named: name)
            #expect(order.sorted(try library.saved().tags).last?.title == name, "a new one goes last")
            order.follow(try library.saved().tags)
        }
        let undo = try #require(try library.store.deleteTag(library.hard))
        order.follow(try library.saved().tags)
        #expect(order.sorted(try library.saved().tags).map(\.title) == ["Cozy", "Zoo", "Able"])
        try library.store.undo(undo)
        #expect(order.sorted(try library.saved().tags).map(\.title) == ["Hard", "Cozy", "Zoo", "Able"], "Undo puts it back in its place")
        #expect(order.sorted(try library.saved().tagUses()).map(\.tag.title) == ["Hard", "Cozy", "Zoo", "Able"])
    }

    @Test func theLastButtonOfTheTagRowNamesTheChosenTag() {
        let wording = MoreTagsWording(others: ["Hard", "Cozy", "Train ride", Self.longName, Self.longName + "x"])
        #expect(wording.title(chosen: []) == "More Tags")
        #expect(wording.title(chosen: ["Train ride"]) == "Train ride")
        #expect(wording.title(chosen: [Self.longName]) == Self.longName, "20 characters show in full")
        #expect(wording.title(chosen: [Self.longName + "x"]) == "1 Other")
        #expect(wording.title(chosen: ["Made since"]) == "1 Other", "the button doesn't grow for a new tag")
        #expect(wording.title(chosen: ["Hard", "Cozy"]) == "2 Others")
        #expect(wording.possibleTitles == ["99 Others", "Cozy", "Hard", "More Tags", "Train ride", Self.longName].sorted())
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

    /// Draws a bubble whose words reach its top right corner without and with the
    /// badge, and looks for letters that are gone.
    @Test
    func theBadgeCoversNoLetter() throws {
        let size = DynamicTypeSize.large
        func letters(_ mark: Bubble.Mark) throws -> (dark: [Bool], width: Int) {
            let view = Bubble(title: "WWWW", mark: mark) {}.fixedSize().padding(10).background(.white)
                .environment(\.dynamicTypeSize, size).environment(\.colorScheme, .light)
            let image = try #require(ImageRenderer(content: view).cgImage)
            var pixels = [UInt8](repeating: 0, count: image.width * image.height)
            let context = try #require(CGContext(data: &pixels, width: image.width, height: image.height, bitsPerComponent: 8,
                                                 bytesPerRow: image.width, space: CGColorSpaceCreateDeviceGray(), bitmapInfo: 0))
            context.draw(image, in: CGRect(x: 0, y: 0, width: image.width, height: image.height))
            return (pixels.map { $0 < 60 }, image.width)
        }
        let plain = try letters(.none), marked = try letters(.some)
        try #require(plain.width == marked.width && plain.dark.count == marked.dark.count)
        #expect(plain.dark.count { $0 } > 50, "the letters are drawn")
        #expect(zip(plain.dark, marked.dark).count { $0 && !$1 } == 0)
    }

    /// The button at the end of the tag row is as large whatever it says.
    @Test
    func theLastButtonOfTheTagRowKeepsItsSize() {
        let size = DynamicTypeSize.large
        let wording = MoreTagsWording(others: ["Train ride", Self.longName])
        func button(_ title: String, _ mark: Bubble.Mark) -> CGSize {
            let bubble = Bubble(title: title, symbol: "tag", mark: mark, isButton: true,
                                otherTitles: wording.possibleTitles) {}
            return UIHostingController(rootView: bubble.dynamicTypeSize(size)).sizeThatFits(in: CGSize(width: 330, height: 1000))
        }
        #expect(button("More Tags", .none) == button("Train ride", .all))
        #expect(button("More Tags", .none) == button(Self.longName, .all))
    }

    /// The list under it doesn't move when tags are chosen or puzzles archived.
    @Test(arguments: [335.0, 358, 370])
    func aHeadingIsAsHighWhateverItSays(_ width: CGFloat) {
        func heading(_ title: String, _ action: String? = "Show All") -> CGFloat {
            height(of: ListHeading(title: title, action: action) {}, width: width, size: .large)
        }
        let name = Self.longName
        for words in [OrganizeWording.heading(count: 0, tags: ["Hard", "Cozy"]), OrganizeWording.heading(count: 150, tags: [name, name]),
                      OrganizeWording.heading(count: 150, tags: [name, name, name]), "13 puzzles, 2 archived, for “lantern” tagged \(name)"] {
            #expect(heading(words) == heading("1 puzzle"), "\(words)")
        }
        #expect(heading("1 puzzle", nil) == heading("1 puzzle"))
    }

    /// Nor do the folders when there is nothing left to continue.
    @Test func theTopOfASeriesPageKeepsItsHeight() {
        func top(_ puzzle: String?) -> CGFloat {
            let item = puzzle.map { PuzzleListItem(puzzle: LibraryPuzzle(id: UUID(), title: $0, summary: ""), tagTitles: []) }
            return height(of: VStack { SeriesTopSection(name: "Manor", onNewPuzzle: {}, continuing: item) }, width: 335, size: .large)
        }
        #expect(top("Manor 15") == top(nil))
        #expect(top(Self.longName) == top(nil))
        #expect(top(Self.longName + " and more of it") == top(nil))
    }

    @Test func theCategoriesFitOneLineWithWholeNames() {
        #expect(SeriesCategoriesLink.lines(for: ["People", "Rooms", "Cakes"])
                == ["People, Rooms, Cakes", "People, Rooms and 1 more", "People and 2 more", "3"])
        #expect(SeriesCategoriesLink.lines(for: ["People"]) == ["People", "1"])
        #expect(SeriesCategoriesLink.lines(for: []) == ["None yet"])
    }

    @Test
    func aRowIsAsTallWhileSelecting() {
        let size = DynamicTypeSize.large
        let folder = LibraryFolder(id: UUID(), seriesID: UUID(), title: "Alexandra Montgomery", position: 0)
        let item = PuzzleListItem(puzzle: LibraryPuzzle(id: UUID(), title: "The long way home", summary: "3 categories, 5 items each"), tagTitles: ["Hard"])
        func folderRow(_ ticked: Set<UUID>?) -> some View {
            FolderRow(group: FolderGroup(folder: folder, puzzles: PuzzleGroup([item])), isOpen: true, ticked: ticked,
                      onToggle: {}, onTick: {}, perform: { _ in })
        }
        func puzzleRow(_ isSelected: Bool?) -> some View {
            OrganizedPuzzleRow(item: item, secondLine: item.puzzle.summary, isSelected: isSelected, onOpen: {}, onMore: {})
        }
        for width in [250.0, 300, 350] {
            #expect(height(of: folderRow(nil), width: width, size: size) == height(of: folderRow([]), width: width, size: size))
            #expect(height(of: folderRow(nil), width: width, size: size) == height(of: folderRow([item.id]), width: width, size: size))
            #expect(height(of: puzzleRow(nil), width: width, size: size) == height(of: puzzleRow(true), width: width, size: size))
        }
    }

    @Test func theTagSheetSaysWhatATickAndAMinusMean() {
        #expect(SelectionTagsSheet.note(forPuzzles: 3).contains("Minus: on some of these."))
        #expect(!SelectionTagsSheet.note(forPuzzles: 1).contains("Minus"), "one puzzle has a tag or not")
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
