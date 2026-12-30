// The sheet that says what an import will change, before it changes anything.

import SwiftData
import SwiftUI

/// Files the person picked for an import, or why they couldn't.
struct ChosenFiles: Identifiable, Sendable {
    let id = UUID()
    let picked: Result<[URL], Error>

    /// Reads them away from the main thread: one in iCloud may have to be downloaded first.
    func read() async throws -> [TransferFile] {
        try await Task.detached {
            try picked.get().map { url in
                let isOpen = url.startAccessingSecurityScopedResource()
                defer { if isOpen { url.stopAccessingSecurityScopedResource() } }
                return TransferFile(name: url.lastPathComponent, data: try Data(contentsOf: url))
            }
        }.value
    }
}

/// Lists what is new and what is replaced. Import saves it all at once.
struct ImportCSVScreen: View {
    let chosen: ChosenFiles
    let onClose: () -> Void

    @Environment(\.modelContext) private var modelContext
    @State private var plan: ImportPlan?
    @State private var problem: String?
    @State private var isSaving = false

    var body: some View {
        NavigationStack {
            Form {
                if let problem {
                    Section { SeriesProblemLabel(problem: problem) } footer: { Text("Nothing was imported.") }
                }
                if plan == nil, problem == nil {
                    Section {
                        HStack(spacing: 12) {
                            ProgressView()
                            Text("Reading the file")
                        }
                        .accessibilityElement(children: .combine)
                    }
                }
                if let plan {
                    Section {
                        ForEach(plan.lines, id: \.self) { line in
                            VStack(alignment: .leading, spacing: 4) {
                                Text(line.title).font(.headline)
                                Text(line.detail).quietText()
                            }
                            .fixedSize(horizontal: false, vertical: true)
                            .accessibilityElement(children: .combine)
                        }
                    } footer: {
                        Text(plan.changesAnything
                             ? "Values in the file replace the ones in the app. Empty cells change nothing, and nothing is deleted."
                             : "Everything in the file is in the app already.")
                    }
                }
            }
            .navigationTitle("Import CSV")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel", action: onClose) }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Import", action: save).disabled(plan?.changesAnything != true || problem != nil)
                }
            }
        }
        .waiting(isSaving ? "Importing" : nil, after: Timing.Waiting.importingShows)
        .task { await read() }
    }

    private func read() async {
        guard plan == nil, problem == nil else { return }
        do {
            plan = try await PuzzleStore(context: modelContext).plan(for: chosen.read())
        } catch is CancellationError {
        } catch {
            problem = error.localizedDescription
        }
    }

    private func save() {
        guard let plan, !isSaving else { return }
        isSaving = true
        Task {
            // The store saves on the main thread, so the wait shows before that starts.
            if plan.isLarge { try? await Task.sleep(for: .seconds(Timing.Waiting.importingStarts)) }
            do {
                try PuzzleStore(context: modelContext).save(plan)
                AccessibilityNotification.Announcement("Imported").post()
                onClose()
            } catch {
                problem = error.localizedDescription
            }
            isSaving = false
        }
    }
}
