// The sheet, opened from an open puzzle's More menu, that puts the puzzle
// in a series, moves it to another, or takes it out.

import SwiftData
import SwiftUI

/// Shows the series a puzzle is in and the ones it could be in. Choosing
/// one, making a new one or leaving the series saves at once; the sheet
/// stays open showing the result at the top, and Done closes it.
struct PuzzleSeriesSheet: View {
    let puzzle: PuzzleRecord
    let onClose: () -> Void

    @Environment(\.modelContext) private var modelContext
    @Query private var series: [SeriesRecord]
    @State private var newName = ""
    /// What is wrong with the typed name, shown under its field.
    @State private var nameProblem: String?
    /// The name of the series this sheet last made.
    @State private var lastMade: String?
    @State private var errorMessage: String?
    @FocusState private var isTyping: Bool

    var body: some View {
        NavigationStack {
            Form {
                currentSection
                if !choices.isEmpty { choicesSection }
                newSeriesSection
            }
            .navigationTitle(current == nil ? "Add to a Series" : "Change Series")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button("Done", action: onClose) }
            }
            // With no series to choose, the only thing to do is name one.
            .onAppear { if series.isEmpty { isTyping = true } }
            .background { ErrorAlert(message: $errorMessage) }
        }
    }

    /// Always the first section, so what the last action did shows in one place.
    private var currentSection: some View {
        Section {
            Text(current?.name ?? PuzzleSeriesWording.noSeries)
                .font(.headline)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityLabel(current.map { "In the series \($0.name)" } ?? PuzzleSeriesWording.noSeries)
            if let current {
                SeriesDestructiveButton(title: "Remove from Series", systemImage: "minus.circle") {
                    run(PuzzleSeriesWording.removed(from: current.name)) { editor.removeFromSeries(puzzle) }
                }
            }
        } header: {
            Text("This puzzle's series")
        } footer: {
            if current != nil {
                Text("Removing it changes nothing in the puzzle, and the series keeps its names.")
            }
        }
    }

    private var choicesSection: some View {
        Section {
            ForEach(choices) { entry in
                Button { add(to: entry) } label: {
                    Text(entry.name)
                        .multilineTextAlignment(.leading)
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .contentShape(.rect)
                }
                .tint(.primary)
                .accessibilityHint(current == nil ? "Adds the puzzle to this series" : "Moves the puzzle to this series")
            }
        } header: {
            Text(current == nil ? "Choose a series" : "Move to another series")
        } footer: {
            Text("The puzzle's names are added to the series' categories, ready to choose in its other puzzles. "
                 + "The puzzle itself doesn't change.")
        }
    }

    private var newSeriesSection: some View {
        Section("New series") {
            SeriesNameField(name: "Series name", text: $newName, onReturn: addToNewSeries)
                .focused($isTyping)
            if let nameProblem { SeriesProblemLabel(problem: nameProblem) }
            Button(current == nil ? "Add to New Series" : "Move to New Series", systemImage: "plus",
                   action: addToNewSeries)
                .disabled(newName.trimmed.isEmpty)
        }
    }

    private var editor: SeriesEditor { SeriesEditor(context: modelContext) }

    /// Every series that is not archived, and the puzzle's own.
    private var entries: [SeriesEntry] {
        SeriesEntries.make(series: series.filter { $0.archivedAt == nil || $0.id == puzzle.seriesID }.map { ($0.id, $0.title) },
                           puzzles: [])
    }

    /// The series the puzzle is in, if it is still saved.
    private var current: SeriesEntry? {
        entries.first { $0.id == puzzle.seriesID }
    }

    /// The series the puzzle could go into.
    private var choices: [SeriesEntry] {
        entries.filter { $0.id != puzzle.seriesID }
    }

    private func add(to entry: SeriesEntry) {
        guard let record = series.first(where: { $0.id == entry.id }) else { return }
        run(PuzzleSeriesWording.added(to: entry.name, moved: current != nil)) { editor.add(puzzle, to: record) }
    }

    /// Makes a series with the typed name and puts the puzzle in it. One
    /// press of Return can be reported twice; the second report finds the
    /// field empty or holding the name just used, and does nothing.
    private func addToNewSeries() {
        let name = newName.trimmed
        if name.nameKey == lastMade?.nameKey { newName = "" }
        guard !newName.trimmed.isEmpty else { return }
        let wasInASeries = current != nil
        nameProblem = editor.add(puzzle, toNewSeriesNamed: name)
        if let nameProblem {
            AccessibilityNotification.Announcement(nameProblem).post()
        } else {
            lastMade = name
            newName = ""
            AccessibilityNotification.Announcement(PuzzleSeriesWording.added(to: name, moved: wasInASeries)).post()
        }
    }

    /// Does an action that needs no typing. Tells VoiceOver it worked, or
    /// shows what went wrong.
    private func run(_ done: String, _ action: () -> String?) {
        if let problem = action() {
            errorMessage = problem
        } else {
            nameProblem = nil
            AccessibilityNotification.Announcement(done).post()
        }
    }
}

/// What the sheet says about what it did.
enum PuzzleSeriesWording {
    static let noSeries = "Not in a series"

    static func added(to series: String, moved: Bool) -> String {
        moved ? "Moved to \(series)" : "Added to \(series)"
    }

    static func removed(from series: String) -> String {
        "Removed from \(series)"
    }
}
