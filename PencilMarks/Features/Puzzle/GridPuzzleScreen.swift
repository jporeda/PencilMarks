// The screen for working on one logic grid puzzle: the grid, with the
// clues, results and notes beside it on wide screens and in a panel that
// opens over the lower part of the screen on narrower ones.

import SwiftUI

/// One open logic grid puzzle: the grid and its panel, with undo, redo and the puzzle menu.
struct GridPuzzleScreen: View {
    let session: GridPuzzleSession
    /// The saved puzzle, for putting it in and out of a series.
    let puzzle: PuzzleRecord

    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    @State private var tab: PuzzlePanelTab = .clues
    @State private var panelSize: PuzzlePanelSize = .hidden
    @State private var isWideEnough = false
    @State private var isHelpShown = false
    @State private var isEditingNames = false
    @State private var isSeriesShown = false
    @State private var isConfirmingRestart = false
    /// Whether the line on how to mark squares is shown. Decided once when
    /// the puzzle opens, so the grid does not move under the person's
    /// finger when they make their first mark.
    @State private var showsMarkingHint = false
    @State private var didChoosePanelDefault = false
    /// True while the panel is full height only because the keyboard came up.
    @State private var isPanelFullForKeyboard = false

    /// The narrowest screen that shows the panel beside the grid. Narrower
    /// screens (iPhone, iPad in portrait or Split View) give the grid the
    /// full width and open the panel over the lower part of the screen.
    private nonisolated static let sideBySideMinimumWidth: CGFloat = 1000
    /// The share of the screen's height the panel takes at `PuzzlePanelSize.half`.
    private nonisolated static let halfPanelShare: CGFloat = 0.45

    /// True when the panel is shown beside the grid.
    private var isSideBySide: Bool {
        horizontalSizeClass == .regular && isWideEnough
    }

    var body: some View {
        GeometryReader { proxy in
            let halfHeight = (proxy.size.height * Self.halfPanelShare).rounded()
            ZStack(alignment: .bottom) {
                HStack(spacing: 0) {
                    VStack(spacing: 0) {
                        statusRow
                        GridBoardView(session: session)
                            .frame(maxWidth: .infinity, maxHeight: .infinity)
                            .overlay(alignment: .bottom) { finishedBadge }
                    }
                    if isSideBySide {
                        Divider()
                        PuzzlePanel(session: session, tab: $tab) { EmptyView() }
                            .frame(width: 360)
                    }
                }
                .padding(.bottom, isSideBySide || panelSize == .hidden ? 0 : halfHeight)
                .accessibilityHidden(!isSideBySide && panelSize == .full)
                if !isSideBySide && panelSize != .hidden {
                    PuzzlePanel(session: session, tab: $tab) { panelControls }
                        .frame(height: panelSize == .full ? proxy.size.height : halfHeight)
                        .background(Color(.systemBackground))
                        .overlay(alignment: .top) { Divider() }
                        .transition(.move(edge: .bottom))
                }
            }
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            if !isSideBySide { bottomBar }
        }
        .onGeometryChange(for: Bool.self) { proxy in
            proxy.size.width >= Self.sideBySideMinimumWidth
        } action: { isWide in
            isWideEnough = isWide
            // An iPad in portrait has room for the grid and the panel
            // together, so the panel starts open there.
            if !didChoosePanelDefault {
                didChoosePanelDefault = true
                if horizontalSizeClass == .regular && !isWide { panelSize = .half }
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillShowNotification)) { _ in
            // Typing in half a screen leaves no room above the keyboard.
            if panelSize == .half {
                panelSize = .full
                isPanelFullForKeyboard = true
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillHideNotification)) { _ in
            if isPanelFullForKeyboard && panelSize == .full { panelSize = .half }
            isPanelFullForKeyboard = false
        }
        .onAppear { showsMarkingHint = !session.canUndo && !session.canRedo }
        .navigationTitle(session.title)
        .navigationBarTitleDisplayMode(.inline)
        // The editor role puts the name beside Back at every width. Left to
        // the system, an iPad's bar may centre it instead.
        .toolbarRole(.editor)
        .toolbar { toolbar }
        .sheet(isPresented: $isHelpShown) {
            NavigationStack {
                HelpSettingsView(session: session)
                    .navigationTitle("Help Settings")
                    .navigationBarTitleDisplayMode(.inline)
                    .toolbar {
                        ToolbarItem(placement: .confirmationAction) {
                            Button("Done") { isHelpShown = false }
                        }
                    }
            }
            .presentationDetents([.medium, .large])
            .presentationSizing(.page)
        }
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
        .alert("Restart this puzzle?", isPresented: $isConfirmingRestart) {
            Button("Restart", role: .destructive) { session.restart() }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("Every mark is cleared and every clue is unticked. Your notes are kept. This can't be undone.")
        }
        .alert("Couldn't save", isPresented: .constant(session.saveError != nil), presenting: session.saveError) { _ in
            Button("OK") {}
        } message: { message in
            Text(message)
        }
    }

    /// A line above the grid, for a puzzle opened with no marks yet, on
    /// how marking works. It stays for the whole visit: nothing above the
    /// grid may appear or disappear while the person is marking, or the
    /// squares would move under their finger.
    @ViewBuilder
    private var statusRow: some View {
        if showsMarkingHint {
            Text("Tap a square once for a cross, twice for a dot, three times to clear it.")
                .font(.subheadline)
                .multilineTextAlignment(.center)
                .padding(.horizontal)
                .padding(.vertical, 6)
                .frame(maxWidth: .infinity)
        }
    }

    /// A badge over the foot of the grid saying the puzzle is finished. An
    /// overlay, so showing it does not move the squares.
    @ViewBuilder
    private var finishedBadge: some View {
        if session.isFinished {
            Label("Finished", systemImage: "checkmark.circle.fill")
                .font(.subheadline.weight(.semibold))
                .padding(.horizontal, 14)
                .padding(.vertical, 8)
                .background(.regularMaterial, in: Capsule())
                .overlay { Capsule().strokeBorder(Color.green, lineWidth: 2) }
                .padding(.bottom, 8)
                .allowsHitTesting(false)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("Finished")
        }
    }

    /// The buttons that resize and close the panel on a narrow screen.
    private var panelControls: some View {
        HStack(spacing: 4) {
            Button(panelSize == .full ? "Make Panel Smaller" : "Make Panel Bigger",
                   systemImage: panelSize == .full ? "chevron.down" : "chevron.up") {
                withAnimation { panelSize = panelSize == .full ? .half : .full }
            }
            Button("Close Panel", systemImage: "xmark") {
                withAnimation { panelSize = .hidden }
            }
        }
        .labelStyle(.iconOnly)
        .buttonStyle(.bordered)
        .controlSize(.large)
    }

    /// Undo, redo and the button that opens and closes the panel, within
    /// thumb reach and never covered by the panel. Used when the panel is
    /// not beside the grid, which also leaves the navigation bar free to
    /// show the puzzle's name in full.
    private var bottomBar: some View {
        HStack(spacing: 12) {
            undoRedoButtons
                .buttonStyle(.bordered)
                .labelStyle(.iconOnly)
            Button {
                withAnimation { panelSize = panelSize == .hidden ? .half : .hidden }
            } label: {
                Group {
                    if panelSize == .hidden {
                        ViewThatFits(in: .horizontal) {
                            Label("Clues, Results & Notes", systemImage: "list.bullet.rectangle")
                                .fixedSize()
                            Text("Clues, Results & Notes").fixedSize()
                            Text("Clues & More").fixedSize()
                        }
                    } else {
                        Label("Back to Grid", systemImage: "square.grid.3x3")
                    }
                }
                .frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            .accessibilityLabel(panelSize == .hidden ? "Clues, Results and Notes" : "Back to Grid")
        }
        .controlSize(.large)
        .dynamicTypeSize(...DynamicTypeSize.accessibility1)
        .padding(.horizontal)
        .padding(.vertical, 8)
        .background(.bar)
    }

    @ViewBuilder
    private var undoRedoButtons: some View {
        Button("Undo", systemImage: "arrow.uturn.backward") { session.undo() }
            .disabled(!session.canUndo)
        Button("Redo", systemImage: "arrow.uturn.forward") { session.redo() }
            .disabled(!session.canRedo)
    }

    @ToolbarContentBuilder
    private var toolbar: some ToolbarContent {
        ToolbarItemGroup(placement: .topBarTrailing) {
            if isSideBySide { undoRedoButtons }
            Menu("More", systemImage: "ellipsis.circle") {
                Button("Help Settings", systemImage: "lifepreserver") { isHelpShown = true }
                Button("Edit Names", systemImage: "pencil") { isEditingNames = true }
                Button(puzzle.seriesID == nil ? "Add to a Series" : "Change Series",
                       systemImage: "square.stack") { isSeriesShown = true }
                Button(session.isFinished ? "Mark as In Progress" : "Mark as Finished",
                       systemImage: session.isFinished ? "arrow.uturn.backward.circle" : "flag.checkered") {
                    session.setFinished(!session.isFinished)
                }
                Button("Restart Puzzle", systemImage: "arrow.counterclockwise", role: .destructive) {
                    isConfirmingRestart = true
                }
            }
        }
    }
}
