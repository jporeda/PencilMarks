// The screen for working on one logic grid puzzle: the grid, with the
// clues, results and notes beside it on wide screens and in a pull-up
// sheet on narrower ones.

import SwiftUI

/// The parts of the side panel.
enum PuzzlePanelTab: String, CaseIterable, Identifiable {
    case clues = "Clues"
    case results = "Results"
    case notes = "Notes"

    var id: String { rawValue }
}

/// One open logic grid puzzle: the grid and its panel, with undo, redo and the puzzle menu.
struct GridPuzzleScreen: View {
    let session: GridPuzzleSession

    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    @State private var tab: PuzzlePanelTab = .clues
    @State private var isPanelShown = false
    @State private var isHelpShown = false
    @State private var isConfirmingRestart = false

    /// The narrowest screen that shows the panel beside the grid. Narrower
    /// screens (iPhone, iPad in portrait or Split View) give the grid the
    /// full width and show the panel in a pull-up sheet.
    private static let sideBySideMinimumWidth: CGFloat = 1000

    var body: some View {
        GeometryReader { proxy in
            let isSideBySide = horizontalSizeClass == .regular
                && proxy.size.width >= Self.sideBySideMinimumWidth
            HStack(spacing: 0) {
                GridBoardView(session: session)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                if isSideBySide {
                    Divider()
                    panel
                        .frame(width: 360)
                }
            }
            .safeAreaInset(edge: .bottom) {
                if !isSideBySide { panelButton }
            }
            .onChange(of: isSideBySide) { _, sideBySide in
                if sideBySide { isPanelShown = false }
            }
        }
        .sheet(isPresented: $isPanelShown) {
            panel
                .presentationDetents([.fraction(0.4), .large])
                .presentationBackgroundInteraction(.enabled(upThrough: .fraction(0.4)))
        }
        .navigationTitle(session.title)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar { toolbar }
        .sheet(isPresented: $isHelpShown) {
            NavigationStack {
                HelpSettingsView(session: session)
                    .navigationTitle("Help")
                    .navigationBarTitleDisplayMode(.inline)
                    .toolbar {
                        ToolbarItem(placement: .confirmationAction) {
                            Button("Done") { isHelpShown = false }
                        }
                    }
            }
            .presentationDetents([.medium, .large])
        }
        .confirmationDialog("Restart this puzzle?", isPresented: $isConfirmingRestart, titleVisibility: .visible) {
            Button("Restart", role: .destructive) { session.restart() }
        } message: {
            Text("Every mark is cleared and every clue is unticked. Your notes are kept. This can't be undone.")
        }
        .alert("Couldn't save", isPresented: .constant(session.saveError != nil), presenting: session.saveError) { _ in
            Button("OK") {}
        } message: { message in
            Text(message)
        }
    }

    private var panel: some View {
        VStack(spacing: 0) {
            Picker("Panel", selection: $tab) {
                ForEach(PuzzlePanelTab.allCases) { Text($0.rawValue).tag($0) }
            }
            .pickerStyle(.segmented)
            .padding()
            switch tab {
            case .clues: CluesPanel(session: session)
            case .results: ResultsTable(session: session)
            case .notes: NotesEditor(session: session)
            }
        }
    }

    private var panelButton: some View {
        Button {
            isPanelShown = true
        } label: {
            Label("Clues, Results & Notes", systemImage: "list.bullet.rectangle")
                .frame(maxWidth: .infinity)
        }
        .buttonStyle(.borderedProminent)
        .controlSize(.large)
        .dynamicTypeSize(...DynamicTypeSize.accessibility1)
        .padding(.horizontal)
        .padding(.bottom, 8)
    }

    @ToolbarContentBuilder
    private var toolbar: some ToolbarContent {
        ToolbarItemGroup(placement: .topBarTrailing) {
            Button("Undo", systemImage: "arrow.uturn.backward") { session.undo() }
                .disabled(!session.canUndo)
            Button("Redo", systemImage: "arrow.uturn.forward") { session.redo() }
                .disabled(!session.canRedo)
            Menu("More", systemImage: "ellipsis.circle") {
                Button("Help Settings", systemImage: "lifepreserver") { isHelpShown = true }
                Button(session.isFinished ? "Mark as In Progress" : "Mark as Finished",
                       systemImage: session.isFinished ? "circle" : "checkmark.circle") {
                    session.setFinished(!session.isFinished)
                }
                Button("Restart Puzzle", systemImage: "arrow.counterclockwise", role: .destructive) {
                    isConfirmingRestart = true
                }
            }
        }
    }
}
