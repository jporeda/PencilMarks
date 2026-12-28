// The sheet that makes a puzzle, whatever it is made from: a form, and a
// button that makes, saves and hands back the puzzle.

import SwiftData
import SwiftUI

/// The form and its button. `onMade` gets the saved puzzle; the caller
/// closes the sheet and opens it.
struct MakeSheet<Choices: View>: View {
    let title: String
    /// Whether the choices are enough to make a puzzle.
    var isReady = true
    /// The work for a seed, run away from the main thread.
    let generate: (UInt64) -> PuzzleMaker.Generate
    let save: (PuzzleStore, GeneratedPuzzle) throws -> PuzzleRecord
    let onMade: (PuzzleRecord) -> Void
    let onCancel: () -> Void
    @ViewBuilder let choices: Choices

    @Environment(\.modelContext) private var modelContext
    @State private var maker = PuzzleMaker()

    var body: some View {
        NavigationStack {
            Form {
                choices
            }
            .disabled(maker.phase != .choosing)
            // The button stays in view; in the title bar it would squeeze the title.
            .safeAreaInset(edge: .bottom) { bottomBar }
            .navigationTitle(title)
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
            if maker.phase == .making {
                ProgressView("Making your puzzle…")
            }
            Button(action: make) {
                Text("Make Puzzle")
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            .tint(PageColor.solid)
            .controlSize(.large)
            .disabled(maker.phase != .choosing || !isReady)
        }
        .fixedSize(horizontal: false, vertical: true)
        .padding()
        .frame(maxWidth: .infinity)
        .background(.bar)
    }

    private var isCancellable: Bool {
        maker.phase == .choosing || maker.phase == .making
    }

    private var isShowingFailure: Binding<Bool> {
        Binding { maker.failure != nil } set: { if !$0 { maker.failure = nil } }
    }

    private func make() {
        let store = PuzzleStore(context: modelContext)
        maker.make(generate(.random(in: .min ... .max)), save: { try save(store, $0) }, open: onMade)
    }

    private func announce(_ phase: PuzzleMaker.Phase) {
        if phase == .making { AccessibilityNotification.Announcement("Making your puzzle").post() }
    }
}
