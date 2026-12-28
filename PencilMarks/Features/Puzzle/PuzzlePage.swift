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

    var body: some View {
        VStack(spacing: 0) {
            if let lock = session.lock { PuzzleLockLine(lock: lock) }
            content
        }
            .frame(maxWidth: PuzzleRoom.widest)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(PageColor.page.ignoresSafeArea())
            .saveErrorAlert(for: session)
    }

    @ViewBuilder
    private var content: some View {
        switch page {
        case .help:
            // A check that solves the puzzle may have put the next page here already.
            HelpPage(session: session, onClose: { if page == .help { close() } })
        case let .allClues(tab): AllCluesPage(session: session, tab: tab, onClose: close)
        case .typeClues: AllCluesPage(session: session, isTypingClues: true, onClose: close)
        case let .clue(id):
            ClueDetailPage(session: session, clueID: id, onClose: close,
                           onOpenAllClues: { page = .allClues($0) })
        case let .clues(item): NamePage(session: session, item: item, onClose: close, onRead: close)
        case .category: CategoryPage(session: session, onClose: close)
        case let .solved(result):
            SolvedPage(session: session, result: result, seriesName: seriesName, onNewPuzzle: onNewPuzzle,
                       onLeave: onLeave, onClose: close)
        case nil: Color.clear
        }
    }

    private func close() { page = nil }
}
