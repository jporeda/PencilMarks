// The pages an open puzzle can show over its grid, and what each one is.

import SwiftUI

/// A page over the grid.
enum PuzzlePage: Hashable {
    case help
    case allClues(AllCluesTab)
    /// All Clues, ready to type one.
    case typeClues
    /// One clue, with the buttons the largest text has no room for.
    case clue(Clue.ID)
    /// The items of a category and their values, with the one that was tapped first, if one was.
    case category(Int, first: Int?)
    /// The table of matches.
    case matches
    case solved(CheckResult)
}

/// Shows one page, and moves from page to page in place.
struct PuzzlePageView: View {
    let session: GridPuzzleSession
    /// Nil once the person has gone back to the grid.
    @Binding var page: PuzzlePage?
    /// The name of the puzzle's series, if it is in one.
    let seriesName: String?
    /// How the photo of the series that was looked at last is enlarged.
    let photoZoom: PhotoZoom
    let onNewPuzzle: () -> Void
    /// Leaves the puzzle.
    let onLeave: () -> Void

    /// The item whose box is open.
    @State private var editing: PuzzleItemRequest?
    @State private var isAddingToSeries = false

    var body: some View {
        VStack(spacing: 0) {
            if let lock = session.lock { PuzzleLockLine(lock: lock) }
            content
        }
            .frame(maxWidth: PuzzleRoom.widest)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(PageColor.page.ignoresSafeArea())
            .fullScreenCover(item: $editing) { request in
                PuzzleItemBox(session: session, request: request) { editing = nil }.presentationBackground(.clear)
            }
            // The box appears in place; a full-screen cover would slide up.
            .transaction(value: editing) { $0.disablesAnimations = true }
            .saveErrorAlert(for: session, isCovered: editing != nil || isAddingToSeries)
            .sheet(isPresented: $isAddingToSeries) {
                PuzzleSeriesSheet(puzzle: session.record) { isAddingToSeries = false }.presentationSizing(.page)
            }
    }

    @ViewBuilder
    private var content: some View {
        switch page {
        case .help:
            // A check that solves the puzzle may have put the next page here already.
            HelpPage(session: session, onClose: { if page == .help { close() } })
        case let .allClues(tab): allClues(tab)
        case .typeClues: allClues(.clues, isTyping: true)
        case let .clue(id):
            ClueDetailPage(session: session, clueID: id, onClose: close,
                           onOpenAllClues: { page = .allClues($0) })
        case let .category(category, first): CategoryPage(session: session, category: category, first: first, onEdit: { edit($0, nil) }, onClose: close)
        case .matches: MatchesPage(session: session, onClose: close)
        case let .solved(result):
            SolvedPage(session: session, result: result, seriesName: seriesName, onNewPuzzle: onNewPuzzle,
                       onLeave: onLeave, onClose: close)
        case nil: Color.clear
        }
    }

    private func allClues(_ tab: AllCluesTab, isTyping: Bool = false) -> some View {
        AllCluesPage(session: session, tab: tab, isTypingClues: isTyping, photoZoom: photoZoom,
                     onAddToSeries: { isAddingToSeries = true }, onEdit: edit, onClose: close)
    }

    private func close() { page = nil }

    private func edit(_ item: ItemRef, _ property: ItemProperty.ID?) {
        if session.canChange() { editing = PuzzleItemRequest(item: item, property: property) }
    }
}
