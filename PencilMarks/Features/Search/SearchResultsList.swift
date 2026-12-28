// The list under the search field: three groups, or every puzzle once
// "Show All" was tapped, and what it says when there is nothing to list.

import SwiftUI

/// Lists what was found. The list itself always stays; messages lie over it.
struct SearchResultsList: View {
    /// Nil before anything was asked for.
    let results: SearchResults?
    let problem: String?
    /// The results are for the words before; they still open.
    let isFaded: Bool
    @Binding var memory: SearchMemory
    /// Told when a finger is on the list, and when it is lifted.
    let onHeld: (Bool) -> Void
    /// Something was tapped or scrolled, so the keyboard can go.
    let onTouch: () -> Void
    let onArchive: (UUID) -> Void
    /// Selecting starts.
    let onSelect: () -> Void
    @Binding var requests: OrganizeRequests

    @Environment(\.openPlace) private var openPlace
    @Environment(\.dynamicTypeSize) private var typeSize

    /// How many of a group show before "Show All".
    private static let limit = 3

    /// Which list this is. Another one starts at its top, with its long
    /// groups folded; the same one, after Back, stays where it was.
    private struct ListID: Hashable {
        let query: SearchQuery?
        let showsAll: Bool
    }

    var body: some View {
        List {
            message
            if let results { rows(results) }
            if memory.seriesID != nil, !memory.query.isEmpty, !memory.isSelecting { allSeriesRow }
        }
        .listSectionSpacing(12)
        .opacity(isFaded ? 0.45 : 1)
        .scrollDismissesKeyboard(.immediately)
        .onScrollPhaseChange { _, phase in onHeld(phase == .tracking || phase == .interacting) }
        .id(ListID(query: results?.query, showsAll: memory.showsAll))
    }

    // MARK: Groups

    @ViewBuilder private func rows(_ results: SearchResults) -> some View {
        if memory.showsAll {
            allPuzzles(results)
        } else {
            places("Series", results.series, isFolder: false)
            places("Folders", results.folders, isFolder: true)
            if !results.puzzles.isEmpty {
                Section {
                    ForEach(results.puzzles.prefix(Self.limit), content: puzzleRow)
                } header: {
                    SearchHeading(title: "Puzzles",
                                  action: results.puzzles.count > Self.limit ? "Show All \(results.puzzles.count)" : nil) {
                        onTouch()
                        memory.showsAll = true
                    }
                }
            }
        }
    }

    @ViewBuilder private func places(_ title: String, _ found: [SearchResult], isFolder: Bool) -> some View {
        if !found.isEmpty {
            SearchPlacesSection(title: title, found: found, limit: Self.limit, isFolder: isFolder) { result in
                onTouch()
                if isFolder {
                    if let owner = result.seriesID { openPlace(.series(owner, folder: result.id)) }
                } else {
                    openPlace(.series(result.id, folder: nil))
                }
            }
        }
    }

    @ViewBuilder private func allPuzzles(_ results: SearchResults) -> some View {
        Section {
            if memory.isSelecting, typeSize.isAccessibilitySize {
                Text("\(memory.selected.intersection(results.puzzles.map(\.id)).count) selected")
                    .font(.headline).foregroundStyle(PageColor.quietText).accessibilityAddTraits(.isHeader)
            }
            ForEach(results.puzzles, content: puzzleRow)
        } header: {
            SearchHeading(title: results.puzzlesHeading,
                          action: memory.isSelecting || results.puzzles.isEmpty ? nil : "Select") {
                onTouch()
                onSelect()
                memory.isSelecting = true
            }
        }
        if !memory.isSelecting, !(results.series.isEmpty && results.folders.isEmpty) {
            Section {
                Button("Show Series and Folders") { memory.showsAll = false }.foregroundStyle(PageColor.link)
            }
        }
    }

    private func puzzleRow(_ result: SearchResult) -> some View {
        SearchPuzzleRow(result: result, isSelected: memory.isSelecting ? memory.selected.contains(result.id) : nil,
                        onOpen: { memory.isSelecting ? toggle(result.id) : open(result) },
                        onMore: {
                            onTouch()
                            requests.puzzleID = result.id
                        })
            .puzzleRowActions(organizeTitle: result.seriesID == nil ? "Tags" : "Folder and Tags", isArchived: result.isArchived,
                              onOrganize: { requests.puzzleID = result.id }, onArchive: { onArchive(result.id) },
                              onDelete: { requests.deleting = .init(puzzles: [result.id]) })
    }

    private func toggle(_ id: UUID) { memory.selected.formSymmetricDifference([id]) }

    /// Opens a puzzle where it was found: at the clue, or with its notes.
    private func open(_ result: SearchResult) {
        onTouch()
        openPlace(result.puzzlePlace)
    }

    /// Goes on in every series with the same words.
    private var allSeriesRow: some View {
        Section {
            Button {
                memory.seriesID = nil
            } label: {
                HStack(spacing: 12) {
                    Image(systemName: "magnifyingglass").accessibilityHidden(true)
                    Text("Search All Series").fixedSize(horizontal: false, vertical: true)
                }
                .foregroundStyle(PageColor.link)
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentShape(.rect)
            }
        }
    }

    // MARK: Messages

    /// A row of the list, so that it scrolls at the largest text sizes.
    @ViewBuilder private var message: some View {
        if let problem {
            SearchMessage(symbol: "exclamationmark.triangle", title: "Search isn't working", text: problem)
        } else if let results, results.isEmpty, !memory.query.isEmpty {
            SearchMessage(symbol: "magnifyingglass", title: results.nothingFound, text: "Check the spelling, or try a shorter word.")
        } else if memory.query.isEmpty {
            Section {
                Text("Looks in series, folders, puzzles, tags, clues, names and your notes.")
                    .quietText()
                    .listRowBackground(Color.clear)
            }
        }
    }
}

extension SearchResult {
    /// Where a tap on a puzzle that was found leads.
    var puzzlePlace: OrganizePlace {
        switch reason {
        case .clue(let clue), .clueNote(let clue): .puzzle(id, clue: clue, notes: false)
        case .notes: .puzzle(id, clue: nil, notes: true)
        case .title, .tag, .itemName, nil: .puzzle(id, clue: nil, notes: false)
        }
    }
}

/// The series or the folders that were found, the first few until "Show All".
private struct SearchPlacesSection: View {
    let title: String
    let found: [SearchResult]
    let limit: Int
    let isFolder: Bool
    let onOpen: (SearchResult) -> Void
    @State private var showsAll = false

    var body: some View {
        Section {
            ForEach(showsAll ? found[...] : found.prefix(limit)) { result in
                SearchPlaceRow(result: result, isFolder: isFolder) { onOpen(result) }
            }
        } header: {
            SearchHeading(title: title, action: found.count > limit && !showsAll ? "Show All \(found.count)" : nil) { showsAll = true }
        }
    }
}

/// A group's heading, with a button at its end or, at the largest text sizes, under it.
private struct SearchHeading: View {
    let title: String
    /// The button's words, or nil for none.
    let action: String?
    let onAction: () -> Void

    var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 12) {
                heading.fixedSize()
                Spacer(minLength: 0)
                button
            }
            VStack(alignment: .leading, spacing: 0) {
                heading
                button
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .textCase(nil)
    }

    private var heading: some View {
        Text(title)
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(PageColor.quietText)
            .fixedSize(horizontal: false, vertical: true)
            .accessibilityAddTraits(.isHeader)
    }

    @ViewBuilder private var button: some View {
        if let action {
            Button(action, action: onAction)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(PageColor.link)
                .fixedSize()
                .frame(minHeight: 44)
        }
    }
}

/// What the page says when there is nothing to list.
private struct SearchMessage: View {
    let symbol: String
    let title: String
    let text: String

    var body: some View {
        VStack(spacing: 8) {
            Image(systemName: symbol).font(.largeTitle).foregroundStyle(PageColor.quietText).accessibilityHidden(true)
            Text(title).font(.headline).accessibilityAddTraits(.isHeader)
            Text(text).quietText()
        }
        .multilineTextAlignment(.center)
        .fixedSize(horizontal: false, vertical: true)
        .padding(.vertical, 24)
        .frame(maxWidth: .infinity)
        .listRowBackground(Color.clear)
    }
}
