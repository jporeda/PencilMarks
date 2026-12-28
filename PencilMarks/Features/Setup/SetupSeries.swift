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

/// What one category of the form is set to, when its puzzle's series has
/// lists to choose from.
enum SetupCategoryChoice: Hashable {
    /// Nothing chosen yet.
    case unset
    case existing(SeriesList.ID)
    /// A name of the person's own, which becomes a list when the puzzle is saved.
    case new
}

/// The saved series to choose from and the choice made. A new series is
/// only a name here until the puzzle is saved, so cancelling leaves nothing behind.
struct SetupSeries: Equatable {
    /// Every saved series that is not archived, by name.
    var all: [PuzzleSeries]
    /// The names of archived series, which a new one can't have.
    var archivedNames: [String] = []
    var choice: SeriesChoice = .none
    /// The name typed for a new series.
    var newName = ""
    /// The categories, by position, whose name is being typed. Kept so a
    /// name field does not vanish when what is typed so far matches a list.
    private(set) var typedCategories: Set<Int> = []
    /// The saved series the form may hold names from.
    private var source: PuzzleSeries?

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
        if taken { return .duplicateSeriesName }
        return archivedNames.contains { $0.nameKey == newName.nameKey } ? .duplicateArchivedSeriesName : nil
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

    // MARK: Moving between series

    /// Call when `choice` has changed. Returns the series the form was
    /// taking names from when the puzzle now goes in another one, so those
    /// names can be cleared (`SetupForm.leave`). None is not another
    /// series; going through it to another still returns the first.
    mutating func seriesLeft() -> PuzzleSeries? {
        guard choice != .none else { return nil }
        let left = source
        source = selected
        guard let left, left.id != selected?.id else { return nil }
        typedCategories = []
        return left
    }

    // MARK: Categories

    /// Whether the chosen series has lists, so categories are chosen from a menu.
    var offersCategories: Bool { selected?.lists.isEmpty == false }

    /// What a category is set to.
    func categoryChoice(for category: Int, in draft: PuzzleDraft) -> SetupCategoryChoice {
        guard let selected, !typedCategories.contains(category) else { return .new }
        if let list = draft.list(for: category, in: selected) { return .existing(list.id) }
        let name = draft.categories.indices.contains(category) ? draft.categories[category].name : ""
        return name.trimmed.isEmpty ? .unset : .new
    }

    /// The series list a category's names can be chosen from. Nil when the
    /// category has no list, or another category is using it.
    func list(for category: Int, in draft: PuzzleDraft) -> SeriesList? {
        guard let selected, let list = draft.list(for: category, in: selected) else { return nil }
        return usableLists(for: category, in: draft).contains(list) ? list : nil
    }

    /// Whether a category's name is typed in a field: always without lists to choose from.
    func typesName(of category: Int, in draft: PuzzleDraft) -> Bool {
        !offersCategories || categoryChoice(for: category, in: draft) == .new
    }

    /// The category that is set to the list with this name, or nil.
    func categoryUsing(listNamed name: String, in draft: PuzzleDraft) -> Int? {
        draft.categories.firstIndex { !name.trimmed.isEmpty && $0.name.nameKey == name.nameKey }
    }

    /// Takes in a series that was changed and saved.
    mutating func update(_ saved: PuzzleSeries) {
        guard let index = all.firstIndex(where: { $0.id == saved.id }) else { return }
        all[index] = saved
        if source?.id == saved.id { source = saved }
    }

    /// Notes that the person is typing a category's name.
    mutating func startTypingName(of category: Int) {
        if offersCategories { typedCategories.insert(category) }
    }

    /// Sets a category to one of the series' lists, or to a new name.
    mutating func choose(_ choice: SetupCategoryChoice, for category: Int, in form: inout SetupForm) {
        guard let selected, choice != categoryChoice(for: category, in: form.draft) else { return }
        let current = form.draft.list(for: category, in: selected)
        switch choice {
        case .unset:
            return
        case .existing(let id):
            guard let list = selected.lists.first(where: { $0.id == id }) else { return }
            typedCategories.remove(category)
            form.move(category: category, from: current, to: list)
        case .new:
            typedCategories.insert(category)
            form.move(category: category, from: current, to: nil)
        }
    }

    /// The chosen series' lists a category can take names from: those no
    /// other category of the draft is using.
    func usableLists(for category: Int, in draft: PuzzleDraft) -> [SeriesList] {
        guard let selected else { return [] }
        let taken = draft.listsUsedElsewhere(than: category, in: selected)
        return selected.lists.filter { !taken.contains($0.id) }
    }
}
