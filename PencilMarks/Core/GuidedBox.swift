// The small boxes of the guided photo import that ask for words: an item's
// name and values, a category's name, a new item, a new category, one clue.
// Which box is open and what is typed in it are part of the unfinished
// puzzle, so both are there again after the app was closed. Pure rules.

import Foundation

/// A box that is open over a page.
enum GuidedBox: Hashable, Sendable {
    case item(GuidedCategory.ID, GuidedCategory.ItemID)
    case categoryName(GuidedCategory.ID)
    case newItem(GuidedCategory.ID)
    /// A category to type, asked on the list of the series' categories.
    case newCategory
    /// One clue, by its place.
    case clue(Int)

    /// What the box is called in `GuidedImport.typed`, for those that have no `GuidedPlace`.
    fileprivate var kind: String? {
        switch self {
        case .categoryName: "categoryName"
        case .newItem: "newItem"
        case .newCategory: "newCategory"
        case .item, .clue: nil
        }
    }
}

/// One field of a box.
struct GuidedBoxField: Hashable, Identifiable, Sendable {
    /// Names the field in `GuidedImport.typed`.
    let id: String
    let label: String
    /// What it holds until something is typed.
    let start: String
    /// Takes several lines, as a clue does.
    var isLong = false
}

extension GuidedImport {
    private static let boxKey = "box"
    private static func fieldKey(_ field: String) -> String { "field." + field }

    /// The box that is open, if one is.
    var box: GuidedBox? {
        switch shownPlace {
        case .editItem(let category, let item): return .item(category, item)
        case .editClue(let index): return .clue(index)
        case .category(let id):
            return typed[Self.boxKey] == "categoryName" ? .categoryName(id) : typed[Self.boxKey] == "newItem" ? .newItem(id) : nil
        case .saved:
            return typed[Self.boxKey] == "newCategory" ? .newCategory : nil
        case .puzzle, .question, .differences, .clues, .cluesText, .unknownPage:
            return nil
        }
    }

    /// Opens a box over the page it belongs to, empty of anything typed before.
    mutating func open(_ box: GuidedBox) {
        typed = [:]
        switch box {
        case .item(let category, let item): place = .editItem(category, item)
        case .clue(let index): place = .editClue(index)
        case .categoryName(let id), .newItem(let id): place = .category(id)
        case .newCategory: place = .saved
        }
        if let kind = box.kind { typed[Self.boxKey] = kind }
    }

    /// Closes the box without using what was typed, and shows the page under it.
    mutating func closeBox() {
        switch place {
        case .editItem(let category, _): place = .category(category)
        case .editClue: place = .clues
        default: break
        }
        typed = [:]
    }

    /// What the box is called.
    var boxTitle: String {
        switch box {
        case .item: "Edit Item"
        case .categoryName: "Category Name"
        case .newItem: "New Item"
        case .newCategory: "New Category"
        case .clue(let index): "Clue \(index + 1)"
        case nil: ""
        }
    }

    /// The fields of the open box, with what each starts with.
    var boxFields: [GuidedBoxField] {
        switch box {
        case .item(let id, let itemID):
            guard let category = category(id), let item = category.found.items.first(where: { $0.id == itemID }) else { return [] }
            var fields = [GuidedBoxField(id: "name", label: "Item name", start: item.name)]
            fields += category.found.columns.map {
                GuidedBoxField(id: "value." + $0.id.uuidString, label: $0.name.trimmed.isEmpty ? "Value" : $0.name, start: item.values[$0.id] ?? "")
            }
            if category.found.items.contains(where: { !$0.notes.trimmed.isEmpty }) {
                fields.append(.init(id: "notes", label: CategoryImport.notesName, start: item.notes, isLong: true))
            }
            return fields
        case .categoryName(let id): return [.init(id: "name", label: "Category name", start: category(id)?.name ?? "")]
        case .newItem: return [.init(id: "name", label: "Item name", start: "")]
        case .newCategory: return [.init(id: "name", label: "Category name", start: "")]
        case .clue(let index): return [.init(id: "clue", label: "Clue", start: clues.texts.indices.contains(index) ? clues.texts[index] : "", isLong: true)]
        case nil: return []
        }
    }

    /// What a field of the open box holds now.
    func boxText(_ field: GuidedBoxField) -> String { typed[Self.fieldKey(field.id)] ?? field.start }

    mutating func setBoxText(_ text: String, for field: GuidedBoxField) { typed[Self.fieldKey(field.id)] = text }

    /// Why Done can't be used yet, or nil. `lists` are the series' categories.
    func boxProblem(lists: [SeriesList]) -> String? {
        let fields = boxFields
        guard let box, let first = fields.first else { return nil }
        let name = boxText(first).trimmed
        switch box {
        case .item(let id, let itemID):
            if name.isEmpty { return "Every item needs a name." }
            let twice = category(id)?.found.items.contains { $0.id != itemID && $0.name.nameKey == name.nameKey } ?? false
            return twice ? "Two items can't both be called \(name)." : nil
        case .categoryName(let id):
            if name.isEmpty { return "The category needs a name." }
            return categories.contains { $0.id != id && $0.isIn && $0.name.nameKey == name.nameKey } ? "\(name) is already in this puzzle." : nil
        case .newItem(let id):
            if name.isEmpty { return "Type the item's name." }
            return category(id)?.found.items.contains { $0.name.nameKey == name.nameKey } ?? false ? "\(name) is in the list already." : nil
        case .newCategory:
            if name.isEmpty { return "Type the category's name." }
            return categories.contains { $0.name.nameKey == name.nameKey } ? "\(name) is already in this puzzle." : nil
        case .clue:
            return nil
        }
    }

    /// Done: uses what was typed and closes the box. Does nothing while `boxProblem(lists:)`
    /// says something. A new category whose name the series has opens with the series' items.
    /// An emptied clue is removed.
    mutating func finishBox(lists: [SeriesList]) {
        guard let box, boxProblem(lists: lists) == nil else { return }
        let fields = boxFields
        let texts = Dictionary(uniqueKeysWithValues: fields.map { ($0.id, boxText($0)) })
        let name = (texts["name"] ?? "").trimmed
        closeBox()
        switch box {
        case .item(let id, let itemID):
            let columns = category(id)?.found.columns ?? []
            let values = Dictionary(uniqueKeysWithValues: columns.compactMap { column in texts["value." + column.id.uuidString].map { (column.id, $0.trimmed) } })
            edit(id) { $0.changeItem(itemID, name: name, notes: texts["notes"]?.trimmed, values: values) }
        case .categoryName(let id):
            edit(id) { $0.name = name }
        case .newItem(let id):
            edit(id) { $0.addItem(named: name) }
        case .newCategory:
            let category = lists.first { $0.name.nameKey == name.nameKey }.map { GuidedCategory(saved: $0) } ?? GuidedCategory(typedNamed: name)
            add(category)
            place = .category(category.id)
        case .clue(let index):
            setClue(at: index, to: texts["clue"] ?? "")
        }
    }
}

extension GuidedImport {
    /// Names what is typed for one question, and for no other, in `typed`.
    static func typedKey(for question: CategoryImport.Question) -> String { questionPrefix + "\(question.subject)" }

    private static let questionPrefix = "question "

    /// Shows another page. A box that was open is closed without using what was typed in it;
    /// an answer half typed for a question stays for when the question is opened again.
    mutating func go(to place: GuidedPlace) {
        typed = typed.filter { $0.key.hasPrefix(Self.questionPrefix) }
        self.place = place
    }

    /// The page to show for `place`: itself, or the nearest page that still makes sense when
    /// what it names is gone, such as a category that was taken out or a question that is answered.
    var shownPlace: GuidedPlace {
        switch place {
        case .puzzle, .clues, .cluesText, .saved:
            return place
        case .question(let id):
            guard let category = category(id) else { return .puzzle }
            return category.openQuestion == nil ? .category(id) : place
        case .category(let id), .differences(let id):
            return category(id) == nil ? .puzzle : place
        case .editItem(let id, let item):
            guard let category = category(id) else { return .puzzle }
            return category.found.items.contains { $0.id == item } ? place : .category(id)
        case .editClue(let index):
            return clues.texts.indices.contains(index) ? place : .clues
        case .unknownPage(let id):
            return unknownPages.contains { $0.id == id } ? place : .puzzle
        }
    }

    /// The place of whatever waits to be looked at next, or the puzzle page.
    func placeOfNext(lists: [SeriesList]) -> GuidedPlace {
        switch nextStep(lists: lists) {
        case .decide(let page): .unknownPage(page)
        case .check(let id): category(id)?.openQuestion == nil ? .category(id) : .question(id)
        case .fix, .photo, .clues, .statements, .save: .puzzle
        }
    }
}
