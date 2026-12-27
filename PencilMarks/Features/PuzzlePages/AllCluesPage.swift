// The page with every clue, the matches and the notes of a puzzle, and the
// same page opened for the clues about one name.

import SwiftUI

/// The parts of the All Clues page.
enum AllCluesTab: String, CaseIterable, Identifiable {
    case clues = "Clues"
    case matches = "Matches"
    case notes = "Notes"

    var id: String { rawValue }
}

/// Every clue of a puzzle, with its matches and notes one tap away.
struct AllCluesPage: View {
    let session: GridPuzzleSession
    /// Goes back to the grid. A clue or a match that was tapped is already open there.
    let onClose: () -> Void

    @State private var tab: AllCluesTab
    @State private var name: ItemRef?
    @State private var isTypingClues: Bool
    @State private var isTypingNotes = false
    @State private var isPasteEmpty = false
    @FocusState private var focus: ClueListField?

    /// Opens at `tab`. `name` limits the clues to those about one name until
    /// the person asks for them all; `isTypingClues` opens the field for
    /// typing clues at once.
    init(session: GridPuzzleSession, tab: AllCluesTab = .clues, name: ItemRef? = nil,
         isTypingClues: Bool = false, onClose: @escaping () -> Void) {
        self.session = session
        self.onClose = onClose
        _tab = State(initialValue: tab)
        _name = State(initialValue: name)
        _isTypingClues = State(initialValue: isTypingClues)
    }

    var body: some View {
        PuzzlePageFrame(title: title, isTyping: focus != nil || isTypingNotes, hasReturn: true, onClose: onClose) {
            if tab == .clues, name == nil { addMenu }
        } content: {
            VStack(spacing: 0) {
                if name == nil { AllCluesTabs(tab: $tab) }
                switch tab {
                case .clues:
                    ClueList(session: session, name: $name, isTypingClues: $isTypingClues,
                             focus: $focus, onPaste: paste, onRead: onClose)
                case .matches:
                    MatchesTable(session: session, onOpen: onClose)
                case .notes:
                    NotesEditor(session: session) { isTypingNotes = $0 }
                }
            }
            .safeAreaInset(edge: .bottom, spacing: 0) { deletedClue }
        }
        .nothingToPasteAlert(isPresented: $isPasteEmpty)
    }

    /// The ways to add clues.
    private var addMenu: some View {
        Menu {
            Button("Type Clues", systemImage: "keyboard") { isTypingClues = true }
            Button("Paste Clues", systemImage: "doc.on.clipboard", action: paste)
        } label: {
            Image(systemName: "ellipsis")
                .font(.system(size: 20, weight: .semibold))
                .foregroundStyle(PageColor.link)
                .frame(width: 44, height: 44)
                .background(PageColor.card, in: Circle())
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Add Clues")
    }

    private func paste() {
        isPasteEmpty = !CluePaste.add(to: session)
    }

    private var title: String {
        guard let name else { return "All Clues" }
        return NumberedClue.title(count: session.clues(about: name).count, about: session.definition.name(of: name))
    }

    /// "Clue 7 deleted." with "Bring It Back".
    @ViewBuilder
    private var deletedClue: some View {
        if tab == .clues, let status = session.status, let offer = status.offer, offer == .bringBackClue {
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 12) {
                    Text(status.text)
                    Spacer(minLength: 0)
                    bringBack(offer)
                }
                VStack(alignment: .leading, spacing: 8) {
                    Text(status.text).fixedSize(horizontal: false, vertical: true)
                    bringBack(offer)
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 8)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(PageColor.card)
            .overlay(alignment: .top) { Divider() }
        }
    }

    private func bringBack(_ offer: PuzzleOffer) -> some View {
        Button(offer.title) { session.accept(offer) }
            .buttonStyle(PageButtonStyle(kind: .soft, isWide: false))
    }
}

/// The clues about one name, opened by tapping the name at the grid's edge.
struct NameCluesPage: View {
    let session: GridPuzzleSession
    let item: ItemRef
    let onClose: () -> Void

    var body: some View {
        AllCluesPage(session: session, name: item, onClose: onClose)
    }
}

/// The row of buttons that switches between the page's parts. Buttons, not
/// a segmented control, so the words grow with the text size.
private struct AllCluesTabs: View {
    @Binding var tab: AllCluesTab

    var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 4) { buttons }
            VStack(spacing: 4) { buttons }
        }
        // Larger, three words don't fit side by side. Pressing and holding
        // one shows it large, as in the system's own bars.
        .dynamicTypeSize(...DynamicTypeSize.accessibility1)
        .padding(.horizontal, 12)
        .padding(.bottom, 8)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var buttons: some View {
        ForEach(AllCluesTab.allCases) { item in
            Button {
                tab = item
            } label: {
                Text(item.rawValue)
                    .fontWeight(.semibold)
                    .fixedSize()
                    .foregroundStyle(tab == item ? Color.white : PageColor.link)
                    .padding(.horizontal, 12)
                    .frame(minHeight: 44)
                    .background(tab == item ? PageColor.solid : Color.clear, in: Capsule())
                    .contentShape(Capsule())
            }
            .buttonStyle(.plain)
            .accessibilityShowsLargeContentViewer { Text(item.rawValue) }
            .accessibilityAddTraits(tab == item ? [.isSelected] : [])
        }
    }
}
