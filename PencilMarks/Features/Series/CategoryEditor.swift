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
    /// The series as last saved.
    private var series: PuzzleSeries
    private var listID: SeriesList.ID?
    /// Set when the sheet is left, after which a name still in the field is not saved.
    private var isClosed = false
    private let editor: SeriesEditor

    /// Edits the category given, or a new one whose name starts as `suggestion`.
    init(editor: SeriesEditor, series: PuzzleSeries, category: SeriesList.ID?, suggestion: String = "") {
        self.editor = editor
        self.series = series
        listID = category
        name = series.lists.first { $0.id == category }?.name ?? suggestion
    }

    /// The category as saved, or nil while it is not.
    var saved: SeriesList? { series.lists.first { $0.id == listID } }

    // MARK: The name

    /// What stops the typed name being used, or nil.
    var nameProblem: SeriesProblem? { series.problemWithList(named: name, replacing: listID) }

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
        if let listID {
            failure = change { try $0.renameList(listID, to: name) }
        } else {
            let list = SeriesList(name: name)
            failure = change { try $0.addList(list) }
            if failure == nil { listID = list.id }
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
        problem(with: item, replacing: nil) ?? changeList { try $0.addItem(item, icon: icon) }
    }

    /// Adds the names of a pasted list that the category doesn't have.
    func addItems(_ names: [String]) -> PasteOutcome {
        var added: [String] = []
        let problem = changeList { added = $0.addItems(names) }
        return problem == nil
            ? PasteOutcome(added: added, leftOutCount: names.count - added.count, problem: nil)
            : PasteOutcome(added: [], leftOutCount: 0, problem: problem)
    }

    /// Takes a pasted list out again. Returns what went wrong, or nil.
    func removeItems(_ names: [String]) -> String? {
        changeList { $0.removeItems(named: names) }
    }

    /// Changes an item. Returns what is wrong with it, or nil.
    func changeItem(at index: Int, to item: String, _ icon: ItemIcon) -> String? {
        problem(with: item, replacing: index) ?? changeList { try $0.changeItem(at: index, to: item, icon: icon) }
    }

    func deleteItem(at index: Int) {
        var item: RemovedItem?
        failure = changeList { item = try $0.removeItem(at: index) }
        if failure == nil, let item { removed.append(item) }
    }

    /// The deleted item that Undo puts back: the last one, passing over any typed in again since.
    var undoable: RemovedItem? { removed.last { saved?.index(ofItem: $0.name) == nil } }

    func undoDelete() {
        guard let item = undoable else { return }
        failure = changeList { try $0.restore(item) }
        if failure == nil { removed.removeAll { $0 == item } }
    }

    /// Deletes the category. Returns whether it is gone.
    func deleteCategory() -> Bool {
        guard let listID else { return true }
        failure = change { try $0.removeList(listID) }
        if failure == nil { close() }
        return failure == nil
    }

    // MARK: Saving

    /// A repeat is named, with the category, since the box covers both.
    private func problem(with item: String, replacing index: Int?) -> String? {
        guard let saved, let found = saved.index(ofItem: item), found != index else { return nil }
        return "\(saved.name) already has \(saved.items[found])."
    }

    private func changeList(_ edit: (inout SeriesList) throws -> Void) -> String? {
        guard let listID else { return SeriesProblem.notFound.errorDescription }
        return change { try $0.editList(listID, edit) }
    }

    private func change(_ edit: (inout PuzzleSeries) throws -> Void) -> String? {
        editor.change(seriesWithID: series.id, edit) { series = $0 }
    }
}

/// What came of adding a pasted list.
struct PasteOutcome: Equatable {
    /// The names added, in the list's order.
    let added: [String]
    /// Names the category had already, or that came twice.
    let leftOutCount: Int
    /// What went wrong when nothing could be saved.
    let problem: String?

    /// Such as "Added 5. Left out 1 already here."
    var text: String {
        let first = added.isEmpty ? "Nothing added." : "Added \(added.count)."
        return leftOutCount > 0 ? "\(first) Left out \(leftOutCount) already here." : first
    }
}
