// The rules of the category sheet: when a category is first saved, and
// saving each change to it as it is made.

import Foundation
import Observation

/// One category being added or changed. A new one is saved once its name is
/// good and the person is done typing it (`commitName`); from then on every
/// change is saved at once. Saves only through `SeriesEditor`.
@MainActor @Observable
final class CategoryEditor {
    /// The name as typed; saved by `commitName`.
    var name: String
    /// What went wrong with the last save of something other than a typed item.
    private(set) var failure: String?
    /// Items deleted here, the last one last.
    private var removed: [RemovedItem] = []
    /// The category as saved, which the pages of its properties edit too.
    let list: ListEditor
    /// Set when the sheet is left, after which a name still in the field is not saved.
    private var isClosed = false

    /// Edits the category given, or a new one whose name starts as `suggestion`.
    init(editor: SeriesEditor, series: PuzzleSeries, category: SeriesList.ID?, suggestion: String = "") {
        list = ListEditor(editor: editor, series: series, listID: category)
        name = series.lists.first { $0.id == category }?.name ?? suggestion
    }

    /// The category as saved, or nil while it is not.
    var saved: SeriesList? { list.list }

    // MARK: The name

    /// What stops the typed name being used, or nil.
    var nameProblem: SeriesProblem? { list.series.problemWithList(named: name, replacing: list.listID) }

    /// The words for `nameProblem`. An empty name for a new category is not called a mistake.
    var nameProblemText: String? {
        if saved == nil, name.trimmed.isEmpty { return nil }
        return nameProblem?.errorDescription
    }

    /// Whether the typed name is the saved one.
    var isNameSaved: Bool { saved?.name == name.trimmed }

    /// Whether closing now would lose nothing.
    var hasNothingToLose: Bool { isNameSaved || (saved == nil && name.trimmed.isEmpty) }

    /// Saves the typed name, and with it a new category. Returns whether
    /// the category is saved under that name.
    @discardableResult
    func commitName() -> Bool {
        guard !isClosed, nameProblem == nil else { return false }
        if isNameSaved { return true }
        if let listID = list.listID {
            failure = list.change { try $0.renameList(listID, to: name) }
        } else {
            failure = list.create(named: name)
        }
        guard failure == nil else { return false }
        name = name.trimmed
        return true
    }

    /// Puts the saved name back in the field.
    func keepName() {
        if let saved { name = saved.name }
    }

    /// Leaves without saving what is typed. What was saved stays.
    func close() { isClosed = true }

    // MARK: Items

    /// The icon a new name would start with.
    func suggestedIcon(for item: String) -> ItemIcon {
        saved?.suggestedIcon(for: item) ?? .suggested(for: item)
    }

    /// Adds one item. Returns what is wrong with it, or nil.
    func addItem(_ item: String, _ icon: ItemIcon) -> String? {
        problem(with: item, replacing: nil) ?? list.changeList { try $0.addItem(item, icon: icon) }
    }

    /// Adds the names of a pasted list that the category doesn't have.
    func addItems(_ names: [String]) -> PasteOutcome {
        var added: [String] = []
        let problem = list.changeList { added = $0.addItems(names) }
        return problem == nil
            ? PasteOutcome(added: added, leftOutCount: names.count - added.count, problem: nil)
            : PasteOutcome(added: [], leftOutCount: 0, problem: problem)
    }

    /// Adds items read from a page, in one save. Returns what went wrong, or nil.
    func addItems(_ plan: CategoryImportPlan) -> String? {
        list.changeList { try plan.apply(to: &$0) }
    }

    /// Takes a pasted list out again. Returns what went wrong, or nil.
    func removeItems(_ names: [String]) -> String? {
        list.changeList { $0.removeItems(named: names) }
    }

    /// Changes an item, and the values given for its properties, in one
    /// save. Returns what is wrong with it, or nil.
    ///
    /// Items are found by name: another device may have changed their places since the sheet was drawn.
    func changeItem(_ name: String, to item: String, _ icon: ItemIcon,
                    values: [ItemProperty.ID: String] = [:]) -> String? {
        problem(with: item, replacing: name) ?? list.changeList {
            guard let index = $0.index(ofItem: name) else { throw SeriesProblem.notFound }
            try $0.changeItem(at: index, to: item, icon: icon)
            for (property, value) in values { try $0.setValue(value, of: property, for: item) }
        }
    }

    func deleteItem(_ name: String) {
        var item: RemovedItem?
        failure = list.changeList {
            guard let index = $0.index(ofItem: name) else { throw SeriesProblem.notFound }
            item = try $0.removeItem(at: index)
        }
        if failure == nil, let item { removed.append(item) }
    }

    /// The deleted item that Undo puts back: the last one, passing over any typed in again since.
    var undoable: RemovedItem? { removed.last { saved?.index(ofItem: $0.name) == nil } }

    func undoDelete() {
        guard let item = undoable else { return }
        failure = list.changeList { try $0.restore(item) }
        if failure == nil { removed.removeAll { $0 == item } }
    }

    /// Deletes the category. Returns whether it is gone.
    func deleteCategory() -> Bool {
        guard let listID = list.listID else { return true }
        failure = list.change { try $0.removeList(listID) }
        if failure == nil { close() }
        return failure == nil
    }

    /// A repeat is named, with the category, since the box covers both.
    private func problem(with item: String, replacing old: String?) -> String? {
        guard let saved, let found = saved.index(ofItem: item), found != old.flatMap(saved.index(ofItem:)) else { return nil }
        return "\(saved.name) already has \(saved.items[found])."
    }
}
