// The puzzles of a series' page: its folders, which open in place, and the
// puzzles in none, or one list when folders are off or a tag is chosen.

import SwiftUI

/// Lays out a `SeriesPage`. Every tap that changes something goes to `perform`.
struct SeriesPuzzleSections: View {
    /// Where the page scrolls to for the puzzles in no folder.
    static let looseID = "loosePuzzles"

    let page: SeriesPage
    /// Whether the series has folders, so a list without them names each puzzle's.
    let hasFolders: Bool
    /// Whether a tag is chosen, so the list is shorter and offers all again.
    let isFiltered: Bool
    let settings: SeriesPageSettings
    let perform: (SeriesPageAction) -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var typeSize

    /// Where a puzzle's row stands, which decides its lines and how far in it is.
    private enum Place { case folder, loose, section, mixedList }

    var body: some View {
        switch page.layout {
        case .folders(let groups, let loose):
            Section {
                ForEach(groups) { group in folder(group) }
            }
            if loose.count > 0 {
                Section {
                    rows(loose.inProgress, .loose)
                    finished(loose, isOpen: settings.$showsFinished, .loose)
                } header: {
                    Text(OrganizeWording.notInAFolder).accessibilityAddTraits(.isHeader)
                }
                .id(Self.looseID)
            }
        case .sections(let group):
            if !group.inProgress.isEmpty {
                Section("In Progress") { rows(group.inProgress, .section) }.id(Self.looseID)
            }
            if group.foldsFinished {
                Section { finished(group, isOpen: settings.$showsFinished, .section) }
            } else if !group.finished.isEmpty {
                Section("Finished") { rows(group.finished, .section) }
            }
        case .oneList(let heading, let items):
            if isFiltered {
                Section {
                    rows(items, .mixedList)
                } header: {
                    ListHeading(title: heading, action: "Show All") { perform(.showAll) }
                }
            } else {
                Section(heading) { rows(items, .mixedList) }
            }
        }
    }

    // MARK: Folders

    @ViewBuilder private func folder(_ group: FolderGroup) -> some View {
        let isOpen = settings.openFolders.ids.contains(group.id)
        let takesPuzzles = page.series.archivedAt == nil && group.folder.archivedAt == nil
        FolderRow(group: group, isOpen: isOpen, ticked: settings.isSelecting ? settings.ticked.ids : nil, takesPuzzles: takesPuzzles,
                  onToggle: { slide(Timing.Series.folderOpens) { settings.openFolders.toggle(group.id) } },
                  onTick: { settings.ticked.ids = PuzzleTicks.toggling(group.puzzles.puzzleIDs, in: settings.ticked.ids) },
                  perform: perform)
        if isOpen {
            if takesPuzzles {
                // Off while selecting rather than gone, so the rows under it stay.
                newPuzzleRow(in: group.folder).disabled(settings.isSelecting).opacity(settings.isSelecting ? 0.4 : 1)
            }
            rows(group.puzzles.inProgress, .folder)
            finished(group.puzzles, isOpen: Binding { settings.openFinished.ids.contains(group.id) } set: { _ in
                settings.openFinished.toggle(group.id)
            }, .folder)
        }
    }

    private func newPuzzleRow(in folder: LibraryFolder) -> some View {
        Button { perform(.newPuzzle(folder: folder.id)) } label: {
            Label(Self.newPuzzleTitle(in: folder.title), systemImage: "plus")
                .foregroundStyle(PageColor.link)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .organizeRowInsets(leading: indent(.folder))
    }

    /// A long name would only repeat the row above.
    static func newPuzzleTitle(in folder: String) -> String {
        folder.count > 20 ? "New Puzzle in this Folder" : "New Puzzle in \(folder)"
    }

    // MARK: Puzzles

    /// The finished puzzles, behind one row when there are more than three.
    @ViewBuilder private func finished(_ group: PuzzleGroup, isOpen: Binding<Bool>, _ place: Place) -> some View {
        if group.foldsFinished {
            FinishedPuzzlesRow(count: group.finished.count, isOpen: Binding { isOpen.wrappedValue } set: { new in
                slide(Timing.Series.finishedOpens) { isOpen.wrappedValue = new }
            })
            .listRowInsets(EdgeInsets(top: 8, leading: indent(place), bottom: 8, trailing: 24))
        }
        if !group.foldsFinished || isOpen.wrappedValue { rows(group.finished, place) }
    }

    private func rows(_ items: [PuzzleListItem], _ place: Place) -> some View {
        ForEach(items) { item in row(item, place) }
    }

    private func row(_ item: PuzzleListItem, _ place: Place) -> some View {
        let isTicked = settings.ticked.ids.contains(item.id)
        return OrganizedPuzzleRow(item: item, secondLine: secondLine(of: item, place),
                                  isSelected: settings.isSelecting ? isTicked : nil, saysFinished: place == .mixedList,
                                  onOpen: {
                                      if settings.isSelecting { settings.ticked.toggle(item.id) } else { perform(.open(puzzle: item.id)) }
                                  }, onMore: { perform(.more(puzzle: item.id)) })
            .organizeRowInsets(leading: indent(place))
            .listRowBackground(settings.isSelecting && isTicked ? PageColor.soft : nil)
            .puzzleActions(isOn: !settings.isSelecting, onMore: { perform(.more(puzzle: item.id)) },
                           onRename: { perform(.rename(puzzle: item.id, from: item.puzzle.title)) },
                           onArchive: { perform(.archive(puzzle: item.id)) }, onDelete: { perform(.delete(puzzle: item.id)) })
    }

    private func secondLine(of item: PuzzleListItem, _ place: Place) -> String {
        guard hasFolders, place == .section || place == .mixedList else { return item.puzzle.summary }
        return item.folderTitle ?? OrganizeWording.notInAFolder
    }

    private func indent(_ place: Place) -> CGFloat { place == .folder && !typeSize.isAccessibilitySize ? 44 : 20 }

    private func slide(_ animation: Animation, _ change: () -> Void) { withAnimation(reduceMotion ? nil : animation, change) }
}
