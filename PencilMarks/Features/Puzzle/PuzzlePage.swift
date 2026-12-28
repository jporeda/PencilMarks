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
    /// A name's properties and the clues that mention it.
    case clues(about: ItemRef)
    /// The items of one category and their values, starting at the people.
    case category
    case solved(CheckResult)
}

/// Shows one page, and moves from page to page in place.
struct PuzzlePageView: View {
    let session: GridPuzzleSession
    /// Nil once the person has gone back to the grid.
    @Binding var page: PuzzlePage?
    /// The name of the puzzle's series, if it is in one.
    let seriesName: String?
    let onNewPuzzle: () -> Void
    /// Leaves the puzzle.
    let onLeave: () -> Void

    /// The item whose box is open.
    @State private var editing: PuzzleItemRequest?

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
            .saveErrorAlert(for: session, isCovered: editing != nil)
    }

    @ViewBuilder
    private var content: some View {
        switch page {
        case .help:
            // A check that solves the puzzle may have put the next page here already.
            HelpPage(session: session, onClose: { if page == .help { close() } })
        case let .allClues(tab): AllCluesPage(session: session, tab: tab, onEdit: edit, onClose: close)
        case .typeClues: AllCluesPage(session: session, isTypingClues: true, onEdit: edit, onClose: close)
        case let .clue(id):
            ClueDetailPage(session: session, clueID: id, onClose: close,
                           onOpenAllClues: { page = .allClues($0) })
        case let .clues(item): NamePage(session: session, item: item, onEdit: { edit(item, $0) }, onClose: close, onRead: close)
        case .category: CategoryPage(session: session, onEdit: { edit($0, nil) }, onClose: close)
        case let .solved(result):
            SolvedPage(session: session, result: result, seriesName: seriesName, onNewPuzzle: onNewPuzzle,
                       onLeave: onLeave, onClose: close)
        case nil: Color.clear
        }
    }

    private func close() { page = nil }

    private func edit(_ item: ItemRef, _ property: ItemProperty.ID?) {
        if session.canChange() { editing = PuzzleItemRequest(item: item, property: property) }
    }
}
