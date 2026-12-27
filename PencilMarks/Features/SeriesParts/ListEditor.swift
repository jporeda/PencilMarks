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
        case deleted(RemovedProperty)
        case added([ItemProperty])

        var text: String {
            switch self {
            case .deleted(let removed): "Deleted \(removed.property.name)"
            case .added(let properties): "Added \(properties.count) properties"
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

    func deleteProperty(_ id: ItemProperty.ID) -> String? {
        var removed: RemovedProperty?
        let problem = changeList { removed = try $0.removeProperty(id) }
        if problem == nil, let removed { propertyUndo = .deleted(removed) }
        return problem
    }

    func undoProperties() -> String? {
        guard let undo = propertyUndo else { return nil }
        let problem = changeList { list in
            switch undo {
            case .deleted(let removed): try list.restore(removed)
            case .added(let properties): for property in properties { _ = try? list.removeProperty(property.id) }
            }
        }
        propertyUndo = nil
        return problem
    }

    func forgetUndo() { propertyUndo = nil }
}
