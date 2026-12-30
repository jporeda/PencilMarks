// The page with every clue, the matches and the notes of a puzzle.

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
    /// How the photo last looked at was enlarged, kept while the puzzle is open.
    let photoZoom: PhotoZoom
    /// Opens the sheet that puts the puzzle in a series.
    let onAddToSeries: () -> Void
    /// Opens an item to change it, at one of its values or at its name.
    let onEdit: (ItemRef, ItemProperty.ID?) -> Void
    /// Goes back to the grid. A clue or a match that was tapped is already open there.
    let onClose: () -> Void

    @State private var tab: AllCluesTab
    /// The name found with "Find a Name", whose page then covers this one.
    @State private var name: ItemRef?
    /// Whether the photos of the series cover this page.
    @State private var showsPhotos = false
    @State private var typing: Clue.Kind?
    @State private var isTypingNotes = false
    @State private var isPasteEmpty = false
    @State private var importing: ImportPurpose?
    @FocusState private var focus: ClueListField?

    /// Opens at `tab`. `isTypingClues` opens the field for typing clues at once.
    init(session: GridPuzzleSession, tab: AllCluesTab = .clues,
         isTypingClues: Bool = false, photoZoom: PhotoZoom = PhotoZoom(), onAddToSeries: @escaping () -> Void = {}, onEdit: @escaping (ItemRef, ItemProperty.ID?) -> Void, onClose: @escaping () -> Void) {
        self.session = session
        self.photoZoom = photoZoom
        self.onAddToSeries = onAddToSeries
        self.onEdit = onEdit
        self.onClose = onClose
        _tab = State(initialValue: tab)
        _typing = State(initialValue: isTypingClues ? .clue : nil)
    }

    var body: some View {
        // Kept underneath, so the list is where it was on the way back.
        ZStack {
            page.accessibilityHidden(name != nil || showsPhotos)
            if let name {
                NamePage(session: session, item: name, backTitle: "All Clues", onEdit: { onEdit(name, $0) },
                         onClose: { self.name = nil }, onRead: onClose)
            }
            if showsPhotos {
                PuzzlePhotos(seriesID: session.record.seriesID, zoom: photoZoom, backTitle: "Back to All Clues",
                             onAddToSeries: onAddToSeries) { showsPhotos = false }
            }
        }
    }

    private var page: some View {
        PuzzlePageFrame(title: "All Clues", isTyping: focus != nil || isTypingNotes, hasReturn: true, onClose: onClose) {
            if tab == .clues {
                CluesMenu(session: session, onPhotos: openPhotos, onType: { typing = $0 }, onPaste: paste, onImport: { importing = $0 })
            }
        } content: {
            VStack(spacing: 0) {
                AllCluesTabs(tab: $tab)
                switch tab {
                case .clues:
                    ClueList(session: session, typing: $typing,
                             focus: $focus, onPaste: paste, onImport: { importing = .clues }, onRead: onClose, onName: { name = $0 })
                case .matches:
                    MatchesTable(session: session, onOpen: onClose)
                case .notes:
                    NotesEditor(session: session) { isTypingNotes = $0 }
                }
            }
            .safeAreaInset(edge: .bottom, spacing: 0) { if tab == .clues { DeletedClueBar(session: session) } }
        }
        .nothingToPasteAlert(isPresented: $isPasteEmpty)
        .sheet(isPresented: Binding { importing != nil } set: { if !$0 { importing = nil } }) {
            ImportPuzzleScreen(purpose: importing ?? .clues, onFinish: take, onCancel: { importing = nil })
                .presentationSizing(.page)
        }
    }

    /// The keyboard goes, as the photos lie over this page.
    private func openPhotos() {
        focus = nil
        showsPhotos = true
    }

    /// Adds the clues and statements read from a page, or opens the field when the person would rather type.
    private func take(_ draft: PuzzleDraft) {
        let kind: Clue.Kind = if case .statements = importing { .statement } else { .clue }
        importing = nil
        session.addClues(draft.clueTexts)
        if draft.clueTexts.isEmpty { typing = kind }
    }

    private func paste() {
        isPasteEmpty = !CluePaste.add(to: session)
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
                    .foregroundStyle(tab == item ? PageColor.solidText : PageColor.link)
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
