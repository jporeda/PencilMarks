// The question before something is deleted forever, with the Archive as the way out.

import SwiftData
import SwiftUI

extension View {
    /// Asks about deleting what `about` holds, then deletes it or archives
    /// it. `about` is nil again once the person has answered. Ask only once
    /// a sheet over the page has closed, or SwiftUI drops the question.
    func deleteQuestion(about: Binding<LibrarySelection?>, onArchived: @escaping (OrganizeUndo) -> Void,
                        onDeleted: @escaping () -> Void) -> some View {
        modifier(DeleteQuestionDialog(chosen: about, onArchived: onArchived, onDeleted: onDeleted))
    }
}

private struct DeleteQuestionDialog: ViewModifier {
    @Binding var chosen: LibrarySelection?
    let onArchived: (OrganizeUndo) -> Void
    let onDeleted: () -> Void

    /// The question with what it is about, kept apart from `chosen`: an
    /// alert clears its binding before its button's action runs.
    private struct Asked {
        let question: DeleteQuestion
        let chosen: LibrarySelection
        /// "Manor" or "3 puzzles", for the wait.
        let name: String
        let puzzleCount: Int
    }

    @Environment(\.modelContext) private var modelContext
    @State private var asked: Asked?
    @State private var isAsking = false
    @State private var wait: String?
    @State private var problem: String?

    func body(content: Content) -> some View {
        content
            // In the background, so it does not compete with the page's own alerts.
            .background { alertHost }
            .background { ErrorAlert(message: $problem) }
            .waiting(wait, after: Timing.Waiting.deletingShows)
            .onChange(of: chosen, initial: true) { ask() }
    }

    private var alertHost: some View {
        Color.clear.alert(asked?.question.title ?? "", isPresented: $isAsking, presenting: asked) { asked in
            Button("Delete Forever", role: .destructive) { delete(asked) }
            if asked.question.offersArchive {
                Button("Archive Instead") { archive(asked) }
            }
            Button("Cancel", role: .cancel) {}
        } message: { asked in
            Text(asked.question.text)
        }
        .onChange(of: isAsking) { if !isAsking { chosen = nil } }
    }

    private func ask() {
        guard let chosen else { return }
        do {
            let store = PuzzleStore(context: modelContext)
            guard let question = try store.deleteQuestion(about: chosen) else {
                // Gone already.
                self.chosen = nil
                return
            }
            let library = try store.libraryContents()
            asked = Asked(question: question, chosen: chosen, name: library.shortName(of: chosen),
                          puzzleCount: library.puzzlesDeleted(with: chosen).count)
            isAsking = true
        } catch {
            self.chosen = nil
            tell(error)
        }
    }

    private func delete(_ asked: Asked) {
        OrganizeWork.run("Deleting \(asked.name)…", puzzles: asked.puzzleCount, wait: $wait,
                         startsAfter: Timing.Waiting.deletingStarts, staysFor: Timing.Waiting.deletingStays) {
            do {
                try PuzzleStore(context: modelContext).deleteForever(asked.chosen)
                PageAnnouncement.say("Deleted \(asked.name)")
                onDeleted()
            } catch {
                tell(error)
            }
        }
    }

    private func archive(_ asked: Asked) {
        do {
            if let undo = try PuzzleStore(context: modelContext).archive(asked.chosen) { onArchived(undo) }
        } catch {
            tell(error)
        }
    }

    private func tell(_ error: Error) {
        Task {
            // SwiftUI drops an alert asked for while another is still closing.
            try? await Task.sleep(for: .seconds(Timing.Organize.deleteProblemWaits))
            problem = error.localizedDescription
        }
    }
}

extension LibraryContents {
    /// The name of the one thing chosen, or how many there are: "3 puzzles".
    func shortName(of chosen: LibrarySelection) -> String {
        let titles = series.filter { chosen.series.contains($0.id) }.map(\.title)
            + folders.filter { chosen.folders.contains($0.id) }.map(\.title)
            + puzzles.filter { chosen.puzzles.contains($0.id) }.map(\.title)
        if titles.count == 1 { return titles[0] }
        return OrganizeWording.list(OrganizeWording.parts(series: chosen.series.count, folders: chosen.folders.count,
                                                          puzzles: chosen.puzzles.count))
    }
}
