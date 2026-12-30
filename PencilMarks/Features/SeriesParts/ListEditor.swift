// Saves changes to one category of a series, for every screen that edits
// it: the category sheet, its properties, and a name's page in a puzzle.

import Foundation
import Observation

/// One category of a series as last saved. Every change is saved at once
/// through `SeriesEditor`, and what is shown follows.
@MainActor @Observable
final class ListEditor {
    /// What the last Undo offer of the Properties page takes back.
    enum PropertyUndo: Hashable {
        case archived(ItemProperty)
        case added([ItemProperty])
        /// The words for it, and the category as it was.
        case combined(String, before: SeriesList)

        var text: String {
            switch self {
            case .archived(let property): "Archived \(property.name)"
            case .added(let properties): "Added \(properties.count) properties"
            case .combined(let text, _): text
            }
        }
    }

    /// The series as last saved.
    private(set) var series: PuzzleSeries
    /// Nil while a new category is not saved yet.
    private(set) var listID: SeriesList.ID?
    private(set) var propertyUndo: PropertyUndo?
    private let editor: SeriesEditor

    init(editor: SeriesEditor, series: PuzzleSeries, listID: SeriesList.ID?) {
        self.editor = editor
        self.series = series
        self.listID = listID
    }

    var list: SeriesList? { series.lists.first { $0.id == listID } }

    /// Saves a new, empty category. Returns what went wrong, or nil.
    func create(named name: String) -> String? {
        let list = SeriesList(name: name)
        let problem = change { try $0.addList(list) }
        if problem == nil { listID = list.id }
        return problem
    }

    /// Changes the series and saves it. Returns what went wrong, or nil.
    func change(_ edit: (inout PuzzleSeries) throws -> Void) -> String? {
        editor.change(seriesWithID: series.id, edit) { series = $0 }
    }

    /// Changes the category and saves it. Returns what went wrong, or nil.
    func changeList(_ edit: (inout SeriesList) throws -> Void) -> String? {
        guard let listID else { return SeriesProblem.notFound.errorDescription }
        return change { try $0.editList(listID, edit) }
    }

    // MARK: Properties

    func setValue(_ value: String, of property: ItemProperty.ID, for item: String) -> String? {
        changeList { try $0.setValue(value, of: property, for: item) }
    }

    func addProperty(_ name: String) -> String? {
        changeList { try $0.addProperty(name) }
    }

    /// Adds the names the category doesn't have. Several suggestions added at once can be undone.
    func addProperties(_ names: [String], offersUndo: Bool = false) -> PasteOutcome {
        var added: [ItemProperty] = []
        let problem = changeList { added = $0.addProperties(names) }
        guard problem == nil else { return PasteOutcome(added: [], leftOutCount: 0, problem: problem) }
        if offersUndo { propertyUndo = .added(added) }
        return PasteOutcome(added: added.map(\.name), leftOutCount: names.count - added.count, problem: nil)
    }

    func archiveProperty(_ property: ItemProperty) -> String? {
        let problem = changeList { try $0.archiveProperty(property.id) }
        if problem == nil { propertyUndo = .archived(property) }
        return problem
    }

    /// Makes one property of two. Undo puts both back.
    func combineProperties(_ combination: PropertyCombination) -> String? {
        guard let before = list else { return SeriesProblem.notFound.errorDescription }
        let problem = changeList { try $0.combine(combination) }
        if problem == nil {
            propertyUndo = .combined("Combined \(combination.first.name) and \(combination.second.name)", before: before)
        }
        return problem
    }

    func bringBackProperty(_ id: ItemProperty.ID) -> String? {
        propertyUndo = nil
        return changeList { try $0.bringBackProperty(id) }
    }

    /// Deletes an archived property with everything filled in for it.
    func deleteForever(_ id: ItemProperty.ID) -> String? {
        propertyUndo = nil
        return changeList { try $0.removeProperty(id) }
    }

    func undoProperties() -> String? {
        guard let undo = propertyUndo else { return nil }
        let problem = changeList { list in
            switch undo {
            case .archived(let property): try list.bringBackProperty(property.id)
            case .added(let properties): for property in properties { try? list.removeProperty(property.id) }
            case .combined(_, let before): list.copyProperties(from: before)
            }
        }
        propertyUndo = nil
        return problem
    }

    /// Whether the properties or what is filled in differ from an earlier copy of the category.
    func hasChangedProperties(since before: SeriesList?) -> Bool {
        guard let before, let list else { return false }
        return !list.hasSameProperties(as: before)
    }

    /// Puts the properties and what was filled in back as they were in an earlier copy.
    func putBackProperties(of before: SeriesList?) -> String? {
        guard let before, hasChangedProperties(since: before) else { return nil }
        propertyUndo = nil
        return changeList { $0.copyProperties(from: before) }
    }

    func forgetUndo() { propertyUndo = nil }
}
