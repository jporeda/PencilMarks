// The "Make a Puzzle" sheet: choose a size, level and theme, and a new
// puzzle is made, saved and handed back to be opened.

import SwiftData
import SwiftUI

/// The form and its button. `onMade` gets the saved puzzle; the caller
/// closes the sheet and opens it.
struct MakePuzzleScreen: View {
    let onMade: (PuzzleRecord) -> Void
    let onCancel: () -> Void

    @Environment(\.modelContext) private var modelContext
    @State private var maker = PuzzleMaker()

    var body: some View {
        NavigationStack {
            Form {
                MakeSizeSection(form: $maker.form)
                MakeLevelSection(form: $maker.form)
                MakeThemeSection(form: $maker.form)
            }
            .disabled(maker.phase != .choosing)
            // The button stays in view; in the title bar it would squeeze the title.
            .safeAreaInset(edge: .bottom) { bottomBar }
            .navigationTitle("Make a Puzzle")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                // Once a puzzle is saved there is nothing left to cancel.
                if isCancellable {
                    ToolbarItem(placement: .cancellationAction) {
                        Button("Cancel") {
                            maker.cancel()
                            onCancel()
                        }
                    }
                }
            }
        }
        .alert("The puzzle couldn't be made", isPresented: isShowingFailure) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(maker.failure ?? "")
        }
        .interactiveDismissDisabled(!isCancellable)
        .onChange(of: maker.phase) { _, phase in announce(phase) }
        .onDisappear { maker.cancel() }
    }

    private var bottomBar: some View {
        VStack(spacing: 12) {
            if case .cameOut(let level) = maker.phase {
                Text(cameOutText(level))
                    .font(.headline)
                    .multilineTextAlignment(.center)
                button("Open Puzzle") { maker.openMade(onMade) }
            } else {
                if maker.phase == .making {
                    ProgressView("Making your puzzle…")
                }
                button("Make Puzzle", action: make)
                    .disabled(maker.phase != .choosing)
            }
        }
        .fixedSize(horizontal: false, vertical: true)
        .padding()
        .frame(maxWidth: .infinity)
        .background(.bar)
    }

    private func button(_ title: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .multilineTextAlignment(.center)
                .frame(maxWidth: .infinity)
        }
        .buttonStyle(.borderedProminent)
        .controlSize(.large)
    }

    private var isCancellable: Bool {
        maker.phase == .choosing || maker.phase == .making
    }

    private var isShowingFailure: Binding<Bool> {
        Binding { maker.failure != nil } set: { if !$0 { maker.failure = nil } }
    }

    private func make() {
        let store = PuzzleStore(context: modelContext)
        maker.make(save: { try store.createMadePuzzle(from: $0) }, open: onMade)
    }

    private func cameOutText(_ level: PuzzleDifficulty) -> String {
        "This one came out \(MakePuzzleForm.name(of: level))."
    }

    private func announce(_ phase: PuzzleMaker.Phase) {
        switch phase {
        case .making: AccessibilityNotification.Announcement("Making your puzzle").post()
        case .cameOut(let level): AccessibilityNotification.Announcement(cameOutText(level)).post()
        case .choosing, .opened: break
        }
    }
}
