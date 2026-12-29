// The screen for working on one logic grid puzzle: a section of the grid
// with the clues under it, and the marking tools at the bottom.

import SwiftData
import SwiftUI

/// One open logic grid puzzle.
struct GridPuzzleScreen: View {
    let session: GridPuzzleSession
    /// The saved puzzle, for putting it in and out of a series.
    let puzzle: PuzzleRecord
    /// Whether the notes show first, for a puzzle found by them.
    var opensNotes = false
    /// Starts another puzzle, in this one's series if it is in one.
    let onNewPuzzle: () -> Void

    @Query private var allSeries: [SeriesRecord]
    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var icons = PuzzleIconCache()
    @State private var page: PuzzlePage?
    /// Whether a section of the whole grid is being chosen, which turns off the title bar's buttons too.
    @State private var choice = SectionChoice()
    @State private var photoZoom = PhotoZoom()
    @State private var nameAngles = NameAnglesChoice()
    /// What Undo shows before it does it, which turns them off as well.
    @State private var nextUndo = UndoPreview()
    @State private var width: CGFloat = 390
    @State private var isEditingNames = false
    @State private var isSeriesShown = false
    @State private var isOrganizing = false
    @State private var isConfirmingRestart = false

    var body: some View {
        let series = allSeries.first { $0.id == puzzle.seriesID }
        VStack(spacing: 0) {
            // Above the puzzle, in room of its own: the grid and controls fit themselves under it.
            if let lock = session.lock { PuzzleLockLine(lock: lock).padding(.bottom, PuzzleRoom.gap) }
            PuzzleWorkspace(session: session, icons: icons.icons(of: session, in: series), page: $page, choice: choice,
                            nameAngles: nameAngles, nextUndo: nextUndo, opensNotes: opensNotes)
        }
            .background(PageColor.page.ignoresSafeArea())
            .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
            .navigationBarTitleDisplayMode(.inline)
            .toolbarRole(.editor)
            // Back closes the panel first, with a button of the screen's own.
            .navigationBarBackButtonHidden(nameAngles.isOn)
            .toolbar {
                PuzzleToolbar(session: session, screenWidth: width, isLargestText: typeSize.isAccessibilitySize,
                              isInSeries: puzzle.seriesID != nil, choice: choice, nameAngles: nameAngles, isUndoReady: nextUndo.isReady,
                              onHelp: { page = .help }, onEditNames: { isEditingNames = true },
                              onSeries: { isSeriesShown = true }, onOrganize: { isOrganizing = true },
                              onRestart: { isConfirmingRestart = true })
            }
            .fullScreenCover(isPresented: isPageShown) {
                PuzzlePageView(session: session, page: $page, seriesName: series?.archivedAt == nil ? series?.title : nil, photoZoom: photoZoom,
                               onNewPuzzle: { leavePage(then: onNewPuzzle) }, onLeave: { leavePage { dismiss() } })
            }
            // Pages change at once, so no tap is lost to an animation.
            .transaction(value: page) { $0.disablesAnimations = true }
            .onChange(of: session.check) { _, check in showSolved(check) }
            .modifier(PuzzleSheets(session: session, puzzle: puzzle, isPageShown: page != nil, isEditingNames: $isEditingNames,
                                   isSeriesShown: $isSeriesShown, isOrganizing: $isOrganizing,
                                   isConfirmingRestart: $isConfirmingRestart))
    }

    private var isPageShown: Binding<Bool> {
        Binding { page != nil } set: { if !$0 { page = nil } }
    }

    private func showSolved(_ check: CheckState) {
        guard case let .done(result) = check, result.verdict == .solved else { return }
        page = .solved(result)
    }

    /// Closes the page, then moves on once it is gone.
    private func leavePage(then next: @escaping () -> Void) {
        page = nil
        Task { next() }
    }
}

/// The title bar's name and buttons.
private struct PuzzleToolbar: ToolbarContent {
    let session: GridPuzzleSession
    let screenWidth: CGFloat
    /// The accessibility text sizes. A title bar doesn't pass these on to what is in it.
    let isLargestText: Bool
    let isInSeries: Bool
    let choice: SectionChoice
    let nameAngles: NameAnglesChoice
    let isUndoReady: Bool
    let onHelp: () -> Void
    let onEditNames: () -> Void
    let onSeries: () -> Void
    /// Opens the sheet with the puzzle's folder and tags.
    let onOrganize: () -> Void
    let onRestart: () -> Void

    /// Off, and a tap does nothing here.
    private var isOff: Bool { nameAngles.isOn || isUndoReady }

    var body: some ToolbarContent {
        if nameAngles.isOn {
            ToolbarItem(placement: .topBarLeading) {
                Button("Back", systemImage: "chevron.backward", action: nameAngles.close).accessibilityHint("Closes Name Angles")
            }
        }
        if #available(iOS 26.0, *) {
            ToolbarItem(placement: .topBarLeading) { title }
                .sharedBackgroundVisibility(.hidden)
        } else {
            ToolbarItem(placement: .topBarLeading) { title }
        }
        ToolbarItem(placement: .topBarTrailing) {
            Button { if choice.holdsTitleBar { choice.cancel() } else { onHelp() } } label: {
                PuzzleHelpLabel(isLargestText: isLargestText, isOff: choice.isOn || isOff)
            }
            .disabled(isOff)
            .accessibilityLabel("Help")
            .accessibilityHint(choice.isOn ? "Cancels Zoom" : "")
        }
        if #available(iOS 26.0, *) { ToolbarSpacer(.fixed, placement: .topBarTrailing) }
        ToolbarItem(placement: .topBarTrailing) {
            if choice.holdsTitleBar {
                Button("More", systemImage: "ellipsis") { choice.cancel() }
                    .tint(choice.isOn ? PageColor.off : nil)
                    .accessibilityHint("Cancels Zoom")
            } else {
                menu.disabled(isOff)
            }
        }
    }

    private var title: some View {
        PuzzleTitle(title: session.title, screenWidth: screenWidth, isLargestText: isLargestText)
    }

    private var menu: some View {
        Menu("More", systemImage: "ellipsis") {
            // A puzzle that can only be looked at keeps its names, series and marks.
            let isLocked = session.lock != nil
            Button("Edit Names", systemImage: "pencil", action: onEditNames).disabled(isLocked)
            Button(isInSeries ? "Change Series" : "Add to a Series", systemImage: "square.stack", action: onSeries)
                .disabled(isLocked)
            Button(isInSeries ? "Folder and Tags" : "Tags", systemImage: "tag", action: onOrganize)
            // The largest text sizes have their own room for names.
            if !isLargestText { Button("Name Angles", systemImage: "angle", action: nameAngles.open) }
            Button(session.isFinished ? "Mark as In Progress" : "Mark as Finished",
                   systemImage: session.isFinished ? "arrow.uturn.backward.circle" : "flag.checkered") {
                session.setFinished(!session.isFinished)
            }
            .disabled(isLocked)
            Button("Restart Puzzle", systemImage: "arrow.counterclockwise", role: .destructive, action: onRestart)
                .disabled(isLocked)
        }
    }
}

/// "Help" with its light bulb; only the word at the largest text sizes.
private struct PuzzleHelpLabel: View {
    let isLargestText: Bool
    let isOff: Bool

    var body: some View {
        HStack(spacing: 6) {
            if !isLargestText { Image(systemName: "lightbulb") }
            Text("Help").font(.system(size: isLargestText ? 22 : 17, weight: .semibold))
        }
        .foregroundStyle(isOff ? PageColor.off : PageColor.link)
        .fixedSize()
    }
}

/// The sheets and alerts of the puzzle's menu.
private struct PuzzleSheets: ViewModifier {
    let session: GridPuzzleSession
    let puzzle: PuzzleRecord
    /// Whether a page is over the grid. It shows its own alert.
    let isPageShown: Bool
    @Binding var isEditingNames: Bool
    @Binding var isSeriesShown: Bool
    @Binding var isOrganizing: Bool
    @Binding var isConfirmingRestart: Bool

    func body(content: Content) -> some View {
        content
            .sheet(isPresented: $isEditingNames) {
                EditNamesScreen(names: PuzzleDraft(title: session.title, definition: session.definition)) { names in
                    let saved = session.setNames(from: names)
                    if saved { isEditingNames = false }
                    return saved
                } onCancel: {
                    isEditingNames = false
                }
                .presentationSizing(.page)
            }
            .sheet(isPresented: $isSeriesShown) {
                PuzzleSeriesSheet(puzzle: puzzle) { isSeriesShown = false }
                    .presentationSizing(.page)
            }
            .sheet(isPresented: $isOrganizing) {
                // Without Archive and Delete, which would take away the puzzle that is open.
                PuzzleOrganizeSheet(puzzleID: puzzle.id, offersRemoval: false, onRemove: { _ in })
            }
            .alert("Restart this puzzle?", isPresented: $isConfirmingRestart) {
                Button("Restart", role: .destructive) { session.restart() }
                Button("Cancel", role: .cancel) {}
            } message: {
                Text("Every mark is cleared and every clue is set back to not done. Your notes are kept. "
                    + "Undo brings them back.")
            }
            .saveErrorAlert(for: session, isCovered: isPageShown || isEditingNames || isSeriesShown || isOrganizing)
    }
}
