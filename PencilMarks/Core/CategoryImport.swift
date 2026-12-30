// A category read from a page, while the person checks it: its items with
// what is known about them, and what has to be asked. Pure data and rules.

import Foundation

/// The items of one category as read from a page and corrected since. It can be
/// written to a file, for a puzzle that is put together over several visits (`GuidedImport`).
struct CategoryImport: Codable, Hashable, Sendable {
    /// Something the cards tell about their items, such as "Vibes".
    struct Column: Codable, Hashable, Identifiable, Sendable {
        var id = UUID()
        var name: String
    }

    struct Item: Codable, Hashable, Identifiable, Sendable {
        var id = UUID()
        var name: String
        var notes = ""
        var values: [Column.ID: String] = [:]
        var drawing: Data?
    }

    /// Something that couldn't be told from the page. The best guess is filled in already.
    struct Question: Codable, Hashable, Identifiable, Sendable {
        enum Subject: Codable, Hashable, Sendable {
            case category
            case item(Item.ID)
            case value(Item.ID, Column.ID)
            case column(Column.ID)
        }

        let subject: Subject
        /// The words as they are on the page.
        var printed: String?
        var picture: Data?
        var id: Subject { subject }
    }

    /// The property that keeps the sentences about an item.
    static let notesName = "Notes"

    var category: String
    var columns: [Column] = []
    var items: [Item]
    var questions: [Question] = []

    /// A plain list of names.
    init(names: [String], category: String) {
        self.category = category
        items = names.map { Item(name: $0) }
    }

    /// The cards of a page. `lists` are the categories the series has;
    /// `target` is the one the items go to when that is decided already.
    init(_ page: PageCards, lists: [SeriesList], target: SeriesList? = nil) {
        items = page.cards.map { Item(name: CardWords.name($0.name.text), notes: $0.notes, drawing: $0.drawing) }
        let guess = page.heading.flatMap { CardWords.category(for: $0.text) }
        category = target?.name ?? guess.map { Self.listName(for: $0, in: lists) }
            ?? page.heading.map { CardWords.bestGuess(for: $0.text) } ?? ""
        if target == nil, guess == nil || page.heading?.isUnclear == true {
            questions.append(Question(subject: .category, printed: page.heading?.text, picture: page.heading?.picture))
        }
        for (item, card) in zip(items, page.cards) where card.name.isUnclear {
            questions.append(Question(subject: .item(item.id), printed: card.name.text, picture: card.name.picture))
        }
        let list = target ?? lists.first { $0.name.nameKey == category.nameKey }
        readValues(of: page.cards, known: list?.properties.map(\.name) ?? [])
        askForMissingValues(of: page.cards)
    }

    /// The series' own category for the same kind of thing, when it has just one.
    private static func listName(for guess: String, in lists: [SeriesList]) -> String {
        if let same = lists.first(where: { $0.name.nameKey == guess.nameKey }) { return same.name }
        let alike = lists.filter { PropertySuggestions.areSameKind($0.name, guess) }
        return alike.count == 1 ? alike[0].name : guess
    }

    // MARK: Values

    private mutating func readValues(of cards: [PageCard], known: [String]) {
        // A last word that several cards share says what the value is about.
        // A word read wrong counts for the clear one it is like.
        func lastWords(_ isWanted: (ReadText) -> Bool) -> [Set<String>] {
            cards.map { Set($0.values.filter(isWanted).compactMap { CardWords.lastWord(of: $0.text)?.property.nameKey }) }
        }
        let every = lastWords { _ in true }
        let clear = Set(lastWords { !$0.isUnclear }.flatMap { $0 })
        let shared = (clear.isEmpty ? Set(every.flatMap { $0 }) : clear).filter { word in
            every.count { $0.contains { ItemImport.areAlike($0, word) } } > 1
        }
        var asked: [String: Column.ID] = [:]
        /// How often each column's values are at a place on the cards.
        var usual: [Int: [Column.ID: Int]] = [:]
        // What is clear comes first, as it helps to tell what the rest is about.
        let all = cards.enumerated().flatMap { index, card in card.values.enumerated().map { (index, $0.offset, $0.element) } }
        for (index, place, value) in all.filter({ !$0.2.isUnclear }) + all.filter(\.2.isUnclear) {
            var meaning = CardWords.meaning(of: value.text)
            let last = CardWords.lastWord(of: value.text)
            if meaning == nil, let last, shared.contains(last.property.nameKey)
                || known.contains(where: { $0.nameKey == last.property.nameKey }) { meaning = last }
            let column: Column.ID
            if value.isUnclear, meaning == nil, let own = usual[place]?.max(by: { $0.value < $1.value })?.key, items[index].values[own] == nil {
                // Misspelled, so its last word may only be like the column's name.
                let name = self[.column(own)]
                column = own
                meaning = last.flatMap { ItemImport.areAlike($0.property, name) ? (name, $0.value) : nil }
            } else if let meaning, let own = self.column(named: meaning.property, known: known, freeFor: index) {
                column = own
            } else {
                // Values at the same place on the cards are about the same thing.
                let key = "\(place)"
                if let old = asked[key], items[index].values[old] == nil {
                    column = old
                } else {
                    let new = Column(name: last?.property ?? "")
                    columns.append(new)
                    asked[key] = new.id
                    questions.append(Question(subject: .column(new.id)))
                    column = new.id
                }
                meaning = nil
            }
            usual[place, default: [:]][column, default: 0] += 1
            items[index].values[column] = meaning?.value ?? CardWords.value(value.text)
            if value.isUnclear {
                questions.append(Question(subject: .value(items[index].id, column), printed: value.text, picture: value.picture))
            }
        }
    }

    /// Asks for what a card lacks that at least half of the page's cards have.
    private mutating func askForMissingValues(of cards: [PageCard]) {
        for (index, card) in cards.enumerated() {
            guard let missing = card.missingValues else { continue }
            for column in columns where items.count(where: { $0.values[column.id] != nil }) * 2 >= cards.count {
                items[index].values[column.id] = ""
                questions.append(Question(subject: .value(items[index].id, column.id), picture: missing.picture))
            }
        }
    }

    /// The column with this name, or one much like a property the category
    /// has. Nil when the card has a value there already.
    private mutating func column(named name: String, known: [String], freeFor index: Int) -> Column.ID? {
        let name = known.first { $0.nameKey == name.nameKey } ?? known.first { ItemImport.areAlike($0, name) } ?? name
        if let found = columns.first(where: { $0.name.nameKey == name.nameKey }) {
            return items[index].values[found.id] == nil ? found.id : nil
        }
        let new = Column(name: name)
        columns.append(new)
        return new.id
    }

    // MARK: Answers

    /// The text a question is about.
    subscript(_ subject: Question.Subject) -> String {
        get {
            switch subject {
            case .category: category
            case .item(let id): items.first { $0.id == id }?.name ?? ""
            case .value(let id, let column): items.first { $0.id == id }?.values[column] ?? ""
            case .column(let id): columns.first { $0.id == id }?.name ?? ""
            }
        }
        set {
            switch subject {
            case .category: category = newValue
            case .item(let id): if let index = items.firstIndex(where: { $0.id == id }) { items[index].name = newValue }
            case .value(let id, let column): if let index = items.firstIndex(where: { $0.id == id }) { items[index].values[column] = newValue }
            case .column(let id): if let index = columns.firstIndex(where: { $0.id == id }) { columns[index].name = newValue }
            }
        }
    }

    /// The name a column gets when the person names it later: the first
    /// "Value 1", "Value 2" and so on that neither the page nor the category has.
    func laterName(for column: Column.ID, in lists: [SeriesList]) -> String {
        let list = lists.first { $0.name.nameKey == category.nameKey }
        let properties = (list?.properties ?? []) + (list?.archivedProperties.map(\.property) ?? [])
        let taken = Set((columns.filter { $0.id != column }.map(\.name) + properties.map(\.name)).map(\.nameKey))
        var number = 1
        while taken.contains("Value \(number)".nameKey) { number += 1 }
        return "Value \(number)"
    }

    /// Whether a question can go without an answer. Only a name with nothing read has to be given: a value can
    /// stay blank, and values nobody named get a name as `laterName(for:in:)` has it.
    private func canGoWithout(_ question: Question) -> Bool {
        switch question.subject {
        case .category, .item: !self[question.subject].trimmed.isEmpty
        case .value, .column: true
        }
    }

    /// Whether "Skip the Rest" is offered: several questions are left from `index` on, and it would skip one.
    func canSkipQuestions(from index: Int) -> Bool {
        let rest = questions.dropFirst(index)
        return rest.count > 1 && rest.contains(where: canGoWithout)
    }

    /// Goes on without the answers from `index` on: what was read stays as it is, and what
    /// couldn't be read stays blank. A name with nothing read is still asked for.
    mutating func skipQuestions(from index: Int, lists: [SeriesList]) {
        for question in questions.dropFirst(index) {
            if case .column(let id) = question.subject, self[question.subject].trimmed.isEmpty {
                self[question.subject] = laterName(for: id, in: lists)
            }
        }
        questions = questions.prefix(index) + questions.dropFirst(index).filter { !canGoWithout($0) }
    }

    /// Leaves out what a question is about, and the questions that go with it.
    mutating func leaveOut(_ subject: Question.Subject) {
        switch subject {
        case .category: return
        case .item(let id): items.removeAll { $0.id == id }
        case .value(let id, let column): if let index = items.firstIndex(where: { $0.id == id }) { items[index].values[column] = nil }
        case .column(let id):
            columns.removeAll { $0.id == id }
            for index in items.indices { items[index].values[id] = nil }
        }
        questions.removeAll { question in
            switch question.subject {
            case .category: false
            case .item(let id): !items.contains { $0.id == id }
            case .value(let id, let column): !items.contains { $0.id == id && $0.values[column] != nil }
            case .column(let id): !columns.contains { $0.id == id }
            }
        }
    }

    /// What stops it being added, or nil.
    var problem: String? {
        if category.trimmed.isEmpty { return "The category needs a name." }
        if items.isEmpty { return "There are no items to add." }
        if items.contains(where: { $0.name.trimmed.isEmpty }) { return "Every item needs a name." }
        if let twice = Self.repeated(items.map(\.name)) { return "Two items are called \(twice)." }
        let used = columns.filter { column in items.contains { $0.values[column.id]?.trimmed.isEmpty == false } }
        if used.contains(where: { $0.name.trimmed.isEmpty }) { return "Every value needs a name." }
        let names = used.map(\.name) + (items.contains { !$0.notes.trimmed.isEmpty } ? [Self.notesName] : [])
        return Self.repeated(names).map { "Two values are called \($0)." }
    }

    private static func repeated(_ names: [String]) -> String? {
        var keys = Set<String>()
        return names.first { !keys.insert($0.nameKey).inserted }?.trimmed
    }

    /// An item's filled values by property name, its notes first.
    fileprivate func filled(_ item: Item) -> [(property: String, text: String)] {
        ([(Self.notesName, item.notes)] + columns.map { ($0.name, item.values[$0.id] ?? "") })
            .filter { !$0.1.trimmed.isEmpty }.map { ($0.0.trimmed, $0.1) }
    }
}

/// A value on the page that differs from the one an item has.
struct ValueConflict: Hashable, Identifiable, Sendable {
    /// The item's name on the page, and in the category.
    let name: String
    let existing: String
    let property: String
    let old: String
    let new: String
    /// Whether the value on the page replaces the one the item has; nil until the person chooses.
    var replaces: Bool?
    var id: [String] { [existing, property] }
}

/// What adding a `CategoryImport` to a category does, with the person's choices.
struct CategoryImportPlan: Hashable, Sendable {
    let source: CategoryImport
    var names: ItemImport
    var values: [ValueConflict]

    /// `list` is the category as it is, or nil for a new one.
    init(_ source: CategoryImport, into list: SeriesList?) {
        self.source = source
        let list = list ?? SeriesList(name: source.category)
        names = ItemImport(source.items.map(\.name), into: list)
        var found: [ValueConflict] = []
        for item in source.items {
            guard let existing = list.index(ofItem: item.name).map({ list.items[$0] })
                    ?? names.conflicts.first(where: { $0.name.nameKey == item.name.nameKey })?.existing else { continue }
            for (property, text) in source.filled(item) {
                guard let own = list.properties.first(where: { $0.name.nameKey == property.nameKey }),
                      let old = list.value(of: own.id, for: existing), old.nameKey != text.nameKey else { continue }
                found.append(ValueConflict(name: item.name.trimmed, existing: existing, property: own.name, old: old, new: text.trimmed))
            }
        }
        values = found
    }

    /// The conflicts there are with the choices made for the names: one added as another item has none.
    func isOpen(_ conflict: ValueConflict) -> Bool {
        names.conflicts.first { $0.name.nameKey == conflict.name.nameKey }?.choice != .addBoth
    }

    /// The source's items as they are called in `list` once this is applied.
    func itemNames(in list: SeriesList) -> [String] {
        source.items.compactMap { item in
            let conflict = names.conflicts.first { $0.name.nameKey == item.name.nameKey && $0.choice == .keep }
            return list.index(ofItem: conflict?.existing ?? item.name).map { list.items[$0] }
        }
    }

    var hasConflicts: Bool { !names.conflicts.isEmpty || !values.isEmpty }

    /// How many conflicts still have no choice. A value of an item that is added as another has none to make.
    var openCount: Int {
        names.conflicts.count { $0.choice == nil } + values.count { isOpen($0) && $0.replaces == nil }
    }

    /// Adds the items and fills in their values. A value the item has stays unless it was chosen to change.
    /// Throws `ImportChoiceProblem.notChosen`, and changes nothing, while a conflict has no choice.
    func apply(to list: inout SeriesList) throws {
        guard openCount == 0 else { throw ImportChoiceProblem.notChosen }
        let before = Set(list.items.map(\.nameKey))
        try names.apply(to: &list)
        for item in source.items {
            let kept = names.conflicts.first { $0.name.nameKey == item.name.nameKey && $0.choice == .keep }?.existing
            let name = kept ?? item.name
            guard let index = list.index(ofItem: name) else { continue }
            if let drawing = item.drawing, !before.contains(name.nameKey), !names.conflicts.contains(where: { $0.name.nameKey == name.nameKey && $0.choice == .change }) {
                var icon = list.icon(for: name)
                icon.picture = drawing
                try list.changeItem(at: index, to: list.items[index], icon: icon)
            }
            for (property, text) in source.filled(item) {
                let own = try list.properties.first { $0.name.nameKey == property.nameKey } ?? list.addProperty(property)
                let replaces = values.first { $0.name.nameKey == item.name.nameKey && $0.property.nameKey == property.nameKey }?.replaces == true
                if replaces || list.value(of: own.id, for: name) == nil { try list.setValue(text, of: own.id, for: name) }
            }
        }
    }
}
