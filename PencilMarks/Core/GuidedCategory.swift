// One category of a puzzle that is put together from photos, step by step:
// what was read or chosen, which items are in the puzzle, which are left out,
// and what the person chose where the series says something else. Pure rules.

import Foundation

/// Something the page and the series say differently, and what was chosen.
struct GuidedDifference: Hashable, Identifiable, Sendable {
    enum Kind: Hashable, Sendable {
        /// A name on the page much like one the category has. `chosen` is nil until the person chooses.
        case name(ItemConflict, chosen: ItemConflict.Choice?)
        /// A value on the page unlike the one the item has. `replaces` is nil until the person chooses.
        case value(ValueConflict, replaces: Bool?)
    }

    let kind: Kind
    /// Names the difference with both sides' words, so a side that changes since makes it a new one.
    let id: String

    var isOpen: Bool {
        switch kind {
        case .name(_, let chosen): chosen == nil
        case .value(_, let replaces): replaces == nil
        }
    }
}

/// One category of a `GuidedImport`. Every item read or listed has a row, whatever happens to it:
/// - ticked: in this puzzle, and in the series;
/// - not ticked: in the series only (an item listed from the series just stays there);
/// - left out: in neither, with its values and drawing.
/// Nothing here ticks or unticks to make a number fit.
struct GuidedCategory: Codable, Hashable, Identifiable, Sendable {
    typealias ItemID = CategoryImport.Item.ID

    /// Where its items came from.
    enum Origin: String, Codable, Sendable {
        case photo, saved, typed
    }

    var id = UUID()
    let origin: Origin
    /// The name, items, values and open questions, as corrected since.
    private(set) var found: CategoryImport
    private(set) var ticked: Set<ItemID>
    private(set) var leftOut: Set<ItemID> = []
    /// Items listed from the series, not read or typed here.
    private(set) var listed: Set<ItemID> = []
    /// How many of `found.questions` the person has gone through.
    var answered = 0
    /// True once Next put it in the puzzle; until then it is being checked.
    var isIn = false
    /// What was chosen for each `GuidedDifference`, by its id.
    private var nameChoices: [String: ItemConflict.Choice] = [:]
    private var valueChoices: [String: Bool] = [:]

    /// A category read from a photo. Everything on the page starts ticked.
    init(read found: CategoryImport) {
        origin = .photo
        self.found = found
        ticked = Set(found.items.map(\.id))
    }

    /// A category the series has, with these of its items ticked.
    init(saved list: SeriesList, ticking names: [String] = []) {
        origin = .saved
        found = CategoryImport(names: list.items, category: list.name)
        listed = Set(found.items.map(\.id))
        let keys = Set(names.map(\.nameKey))
        ticked = Set(found.items.filter { keys.contains($0.name.nameKey) }.map(\.id))
    }

    /// A category the person types, with no items yet.
    init(typedNamed name: String) {
        origin = .typed
        found = CategoryImport(names: [], category: name)
        ticked = []
    }

    // MARK: Reading

    var name: String {
        get { found.category }
        set { found.category = newValue }
    }

    /// The question to ask now, or nil when all are gone through.
    var openQuestion: CategoryImport.Question? {
        found.questions.indices.contains(answered) ? found.questions[answered] : nil
    }

    var tickedCount: Int { ticked.count }

    /// The ticked items' names, in the order of the rows.
    var tickedNames: [String] { found.items.filter { ticked.contains($0.id) }.map(\.name.trimmed) }

    /// What goes to the series: everything but what is left out, and of the
    /// items listed from the series only the ticked ones.
    var kept: CategoryImport {
        var result = found
        result.items.removeAll { leftOut.contains($0.id) || (listed.contains($0.id) && !ticked.contains($0.id)) }
        result.questions = []
        return result
    }

    /// What stops it going in the puzzle apart from the number of items, or nil.
    var problem: String? {
        if ticked.isEmpty, !found.category.trimmed.isEmpty { return "No item is ticked." }
        return kept.problem
    }

    /// Whether the item's row offers Leave Out: only for one that isn't ticked and was read or typed
    /// here. The series has the others already.
    func canLeaveOut(_ item: ItemID) -> Bool { !listed.contains(item) && !ticked.contains(item) }

    // MARK: Ticks and leaving out

    /// Puts an item in the puzzle or takes it out. A left-out item stays out until it is put back.
    mutating func setTicked(_ isOn: Bool, _ item: ItemID) {
        guard found.items.contains(where: { $0.id == item }), !leftOut.contains(item) else { return }
        if isOn { ticked.insert(item) } else { ticked.remove(item) }
    }

    mutating func untickAll() { ticked = [] }

    /// Ticks the items with these names and no others, as "Same 4 as" the last puzzle does.
    mutating func tickOnly(_ names: [String]) {
        let keys = Set(names.map(\.nameKey))
        ticked = Set(found.items.filter { keys.contains($0.name.nameKey) && !leftOut.contains($0.id) }.map(\.id))
    }

    /// Keeps an item out of the puzzle and of the series. Its row stays, and the questions about it go.
    mutating func leaveOut(_ item: ItemID) {
        guard found.items.contains(where: { $0.id == item }), !listed.contains(item) else { return }
        leftOut.insert(item)
        ticked.remove(item)
        dropQuestions { subject in
            switch subject {
            case .item(let id), .value(let id, _): id == item
            case .category, .column: false
            }
        }
    }

    /// Takes back `leaveOut(_:)`. The item is in the series again, and not ticked.
    mutating func putBack(_ item: ItemID) { leftOut.remove(item) }

    // MARK: Correcting

    /// Answers a question, or corrects the same words later.
    mutating func setText(_ text: String, for subject: CategoryImport.Question.Subject) { found[subject] = text }

    /// Goes on without answering the questions that are left (`CategoryImport.skipQuestions(from:lists:)`).
    mutating func skipQuestions(lists: [SeriesList]) { found.skipQuestions(from: answered, lists: lists) }

    /// Leaves out what a question is about. An item keeps its row (`leaveOut(_:)`).
    mutating func leaveOut(_ subject: CategoryImport.Question.Subject) {
        if case .item(let id) = subject { return leaveOut(id) }
        let before = found.questions.map(\.subject)
        found.leaveOut(subject)
        let after = Set(found.questions.map(\.subject))
        answered -= before.prefix(answered).count { !after.contains($0) }
    }

    /// Changes an item's name, notes and values in one step, as Edit Item's Done does.
    mutating func changeItem(_ item: ItemID, name: String, notes: String? = nil, values: [CategoryImport.Column.ID: String] = [:]) {
        guard let index = found.items.firstIndex(where: { $0.id == item }) else { return }
        found.items[index].name = name
        if let notes { found.items[index].notes = notes }
        for (column, text) in values where found.columns.contains(where: { $0.id == column }) {
            found.items[index].values[column] = text
        }
    }

    /// Adds a typed item, ticked, and returns its id. An empty name, or one the category has, adds nothing.
    @discardableResult
    mutating func addItem(named name: String) -> ItemID? {
        guard !name.trimmed.isEmpty, !found.items.contains(where: { $0.name.nameKey == name.nameKey }) else { return nil }
        let item = CategoryImport.Item(name: name.trimmed)
        found.items.append(item)
        ticked.insert(item.id)
        return item.id
    }

    /// Adds the items of another photo of the same category, ticked. Values go to the column with the
    /// same name; an item it has already, spelled the same, is not added twice.
    mutating func add(_ more: CategoryImport) {
        var columns: [CategoryImport.Column.ID: CategoryImport.Column.ID] = [:]
        for column in more.columns {
            if let own = found.columns.first(where: { !$0.name.trimmed.isEmpty && $0.name.nameKey == column.name.nameKey }) {
                columns[column.id] = own.id
            } else {
                found.columns.append(column)
                columns[column.id] = column.id
            }
        }
        var added: Set<ItemID> = []
        for var item in more.items where !found.items.contains(where: { $0.name.nameKey == item.name.nameKey }) {
            item.values = Dictionary(uniqueKeysWithValues: item.values.compactMap { key, text in columns[key].map { ($0, text) } })
            found.items.append(item)
            ticked.insert(item.id)
            added.insert(item.id)
        }
        found.questions += more.questions.compactMap { question in
            switch question.subject {
            case .category: nil
            case .item(let id): added.contains(id) ? question : nil
            case .value(let id, let column):
                added.contains(id) ? columns[column].map { .init(subject: .value(id, $0), printed: question.printed, picture: question.picture) } : nil
            case .column(let id): columns[id] == id ? question : nil
            }
        }
    }

    /// Forgets the pictures of the words that were asked about. Called once the page is checked.
    mutating func dropSnippets() {
        for index in found.questions.indices { found.questions[index].picture = nil }
    }

    /// The pictures of the words asked about, by the question's place. They are kept apart from the rest.
    var snippets: [Int: Data] {
        Dictionary(uniqueKeysWithValues: found.questions.enumerated().compactMap { index, question in question.picture.map { (index, $0) } })
    }

    /// Puts back pictures that `snippets` gave.
    mutating func setSnippets(_ pictures: [Int: Data]) {
        for (index, picture) in pictures where found.questions.indices.contains(index) { found.questions[index].picture = picture }
    }

    private mutating func dropQuestions(_ isGoing: (CategoryImport.Question.Subject) -> Bool) {
        answered -= found.questions.prefix(answered).count { isGoing($0.subject) }
        found.questions.removeAll { isGoing($0.subject) }
    }

    // MARK: Differences with the series

    /// Whether the category has an item spelled the same.
    func isSaved(_ item: ItemID, in list: SeriesList?) -> Bool {
        guard let list, let name = found.items.first(where: { $0.id == item })?.name else { return false }
        return list.index(ofItem: name).map { list.items[$0] == name.trimmed } ?? false
    }

    /// What the page and the category (nil for a new one) say differently, with the choices so far.
    /// A value of an item that is added as another item is no difference.
    func differences(from list: SeriesList?) -> [GuidedDifference] {
        let plan = CategoryImportPlan(kept, into: list)
        let names = plan.names.conflicts.map { conflict in
            GuidedDifference(kind: .name(conflict, chosen: nameChoices[Self.key(conflict)]), id: Self.key(conflict))
        }
        let addedBoth = Set(plan.names.conflicts.filter { nameChoices[Self.key($0)] == .addBoth }.map(\.name.nameKey))
        let values = plan.values.filter { !addedBoth.contains($0.name.nameKey) }.map { conflict in
            GuidedDifference(kind: .value(conflict, replaces: valueChoices[Self.key(conflict)]), id: Self.key(conflict))
        }
        return names + values
    }

    func hasOpenDifferences(from list: SeriesList?) -> Bool { differences(from: list).contains(where: \.isOpen) }

    mutating func choose(_ choice: ItemConflict.Choice, for conflict: ItemConflict) {
        guard conflict.choices.contains(choice) else { return }
        nameChoices[Self.key(conflict)] = choice
    }

    /// Whether the value on the page replaces the one the item has.
    mutating func choose(replaces: Bool, for conflict: ValueConflict) {
        valueChoices[Self.key(conflict)] = replaces
    }

    /// What saving does to the category, with the choices made. Nil while a
    /// difference has no choice: nothing is chosen for the person.
    func plan(into list: SeriesList?) -> CategoryImportPlan? {
        guard !hasOpenDifferences(from: list) else { return nil }
        var plan = CategoryImportPlan(kept, into: list)
        for index in plan.names.conflicts.indices {
            guard let choice = nameChoices[Self.key(plan.names.conflicts[index])] else { return nil }
            plan.names.conflicts[index].choice = choice
        }
        for index in plan.values.indices {
            plan.values[index].replaces = valueChoices[Self.key(plan.values[index])] ?? false
        }
        return plan
    }

    /// Says so when two names on the page were both chosen to be one item the series has:
    /// they would be one item, and the puzzle needs two. Nil while a difference has no
    /// choice, and when every name stays an item of its own.
    func sharedItemProblem(in list: SeriesList?) -> String? {
        guard let plan = plan(into: list) else { return nil }
        let kept = plan.names.conflicts.filter { $0.choice == .keep }
        for conflict in kept {
            let same = kept.filter { $0.existing.nameKey == conflict.existing.nameKey }.map(\.name)
            if same.count > 1 { return "\(same[0]) and \(same[1]) can't both be \(conflict.existing). Choose something else for one of them." }
        }
        return nil
    }

    /// The ticked items as they are called in the series once `plan` is applied.
    func puzzleItems(with plan: CategoryImportPlan) -> [String] {
        tickedNames.map { name in
            plan.names.conflicts.first { $0.name.nameKey == name.nameKey && $0.choice == .keep }?.existing ?? name
        }
    }

    private static func key(_ conflict: ItemConflict) -> String { "name|\(conflict.name)|\(conflict.existing)" }

    private static func key(_ conflict: ValueConflict) -> String {
        "value|\(conflict.existing)|\(conflict.property)|\(conflict.old)|\(conflict.new)"
    }
}
