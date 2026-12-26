// The Series row of the setup form: which series the new puzzle goes in,
// or the name of a new one. No views here.

import Foundation

/// What the Series row is set to.
enum SeriesChoice: Hashable {
    case none
    case existing(PuzzleSeries.ID)
    /// A series that is made, with the typed name, when the puzzle is saved.
    case new
}

/// The saved series to choose from and the choice made. A new series is
/// only a name here until the puzzle is saved, so cancelling leaves nothing behind.
struct SetupSeries: Equatable {
    /// Every saved series, by name.
    var all: [PuzzleSeries]
    var choice: SeriesChoice = .none
    /// The name typed for a new series.
    var newName = ""

    init(all: [PuzzleSeries] = []) {
        self.all = all
    }

    /// Starts a new puzzle in the series the last one was saved in, when
    /// that series is still saved; otherwise the choice stays None.
    mutating func start(with last: PuzzleSeries.ID?) {
        guard choice == .none, let last, all.contains(where: { $0.id == last }) else { return }
        choice = .existing(last)
    }

    /// The saved series that is chosen, or nil for none and for a new one.
    var selected: PuzzleSeries? {
        guard case .existing(let id) = choice else { return nil }
        return all.first { $0.id == id }
    }

    /// The choice in words, for the row.
    var label: String {
        switch choice {
        case .none: "None"
        case .existing: selected?.name ?? "None"
        case .new: "New Series"
        }
    }

    /// What stops a new series being made with the typed name, or nil.
    /// `PuzzleStore.createSeries` checks again when the puzzle is saved.
    var problem: SeriesProblem? {
        guard choice == .new else { return nil }
        if let problem = PuzzleSeries(name: newName).problem { return problem }
        let taken = all.contains { $0.name.nameKey == newName.nameKey }
        return taken ? .duplicateSeriesName : nil
    }

    /// What stops the puzzle being saved in the chosen series, in words,
    /// or nil: a new series' name, or two categories with one name, which
    /// a series would keep as a single list. Nil when no series is chosen.
    func problemMessage(for draft: PuzzleDraft) -> String? {
        guard choice != .none else { return nil }
        if let problem { return problem.errorDescription }
        let names = draft.categories.map(\.name.nameKey).filter { !$0.isEmpty }
        guard Set(names).count != names.count else { return nil }
        return "Two categories have the same name. In a series each needs its own."
    }

    /// Whether a typed series name would be lost by throwing the form away.
    var hasContent: Bool { choice == .new && !newName.trimmed.isEmpty }

    /// The chosen series' lists a category can take names from: those no
    /// other category of the draft is using.
    func usableLists(for category: Int, in draft: PuzzleDraft) -> [SeriesList] {
        guard let selected else { return [] }
        let taken = draft.listsUsedElsewhere(than: category, in: selected)
        return selected.lists.filter { !taken.contains($0.id) }
    }
}
