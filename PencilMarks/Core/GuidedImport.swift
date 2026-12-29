// A puzzle that is put together from photos, step by step, before it is
// saved: its name, categories, clues, and where the person is. Pure rules,
// no storage or UI. What stops it being saved is in `Core/GuidedImportReady.swift`.

import Foundation

/// A category with more or fewer ticked items than the puzzle has in each.
enum GuidedCountProblem: Hashable, Sendable {
    case tooMany(Int)
    case tooFew(Int)

    /// Said under the category's name on the puzzle page.
    var rowText: String {
        switch self {
        case .tooMany(let count): "\(count) too many"
        case .tooFew(let count): "\(count) more needed"
        }
    }
}

/// A clue that still has a name which was in the puzzle and isn't now.
struct GuidedStaleName: Hashable, Sendable {
    /// The clue's place, from 0.
    let clue: Int
    let name: String

    var text: String { "Clue \(clue + 1) still says \(name)" }
}

/// What happened to a photo once it was read.
enum GuidedTaken: Hashable, Sendable {
    /// It is this category, to be checked.
    case category(GuidedCategory.ID)
    /// It went to the clues, which now are this many.
    case clues(count: Int)
    /// It looks like clues though a category was asked for; the person says which.
    case asked(GuidedUnknownPage.ID)
    case noWords
}

/// What Next on a category's page did.
enum GuidedNextOutcome: Hashable, Sendable {
    case added
    /// The series says something else; the person chooses first.
    case differences
    case refused(String)
}

/// An unfinished puzzle of one series. Nothing in it is in the series until
/// `applied(to:)` is saved, so throwing it away leaves the series as it was.
///
/// The number of items in each category is the first added category's, and
/// later ones must match it. Only the person ticks and unticks.
struct GuidedImport: Codable, Hashable, Sendable {
    private(set) var name = ""
    /// Whether the person typed the name; a typed name is never replaced by a page's title.
    private(set) var isNameTyped = false
    /// The folder of the series the puzzle goes in, or nil for none.
    var folderID: UUID?
    /// Every category in the puzzle's order: those in the puzzle and those still being checked.
    private(set) var categories: [GuidedCategory] = []
    /// How many items each category of the puzzle has; nil while none is in it.
    private(set) var itemCount: Int?
    /// The number before "Use 5 of Everything", to go back to; nil once every category fits.
    private(set) var countBefore: Int?
    private(set) var clues = GuidedClues()
    /// Names that were in the puzzle and aren't now. A clue may still have one.
    private(set) var formerNames: [String] = []
    /// Photos not read yet, in the order they were taken.
    var waiting: [GuidedPhoto] = []
    private(set) var unknownPages: [GuidedUnknownPage] = []
    /// The page that is open.
    var place = GuidedPlace.puzzle
    /// What is typed on the open page and not taken yet, by field.
    var typed: [String: String] = [:]

    init(folderID: UUID? = nil) {
        self.folderID = folderID
    }

    // MARK: Reading

    var inPuzzle: [GuidedCategory] { categories.filter(\.isIn) }
    var checking: [GuidedCategory] { categories.filter { !$0.isIn } }

    func category(_ id: GuidedCategory.ID) -> GuidedCategory? { categories.first { $0.id == id } }

    /// The category of this puzzle that uses a category of the series, by name.
    func categoryUsing(listNamed name: String) -> GuidedCategory? {
        categories.first { $0.isIn && $0.name.nameKey == name.nameKey }
    }

    /// True when nothing has been done yet, so there is nothing to continue.
    var isUntouched: Bool {
        name.trimmed.isEmpty && categories.isEmpty && clues.text.trimmed.isEmpty && waiting.isEmpty && unknownPages.isEmpty
    }

    /// The names in the puzzle now, of every category.
    private var puzzleNames: [String] { inPuzzle.flatMap(\.tickedNames) }

    // MARK: The name

    mutating func typeName(_ text: String) {
        name = text
        isNameTyped = !text.trimmed.isEmpty
        fillName()
    }

    /// The name is the clue page's title for as long as none is typed.
    private mutating func fillName() {
        if !isNameTyped { name = clues.title }
    }

    // MARK: Categories

    /// Adds a category to be checked, after the others.
    mutating func add(_ category: GuidedCategory) {
        var category = category
        category.isIn = false
        categories.append(category)
    }

    /// Changes one category. Whether it is in the puzzle changes only through `next(_:lists:)` and `remove(_:)`.
    mutating func edit(_ id: GuidedCategory.ID, _ change: (inout GuidedCategory) -> Void) {
        guard let index = categories.firstIndex(where: { $0.id == id }) else { return }
        tracking { work in
            let isIn = work.categories[index].isIn
            change(&work.categories[index])
            work.categories[index].id = id
            work.categories[index].isIn = isIn
            // The only category in the puzzle says how many items there are.
            let count = work.categories[index].tickedCount
            if isIn, work.inPuzzle.count == 1, GridDefinition.itemCountRange.contains(count) { work.itemCount = count }
        }
    }

    /// Takes a category out of the puzzle, or stops checking it.
    mutating func remove(_ id: GuidedCategory.ID) {
        tracking { $0.categories.removeAll { $0.id == id } }
    }

    /// How a category's ticked items differ from the number the others have, or from
    /// the 3 to 8 a puzzle allows while it is the only one.
    func countProblem(for id: GuidedCategory.ID) -> GuidedCountProblem? {
        guard let category = category(id) else { return nil }
        let count = category.tickedCount, range = GridDefinition.itemCountRange
        if let itemCount, inPuzzle.contains(where: { $0.id != id }) {
            return count > itemCount ? .tooMany(count - itemCount) : count < itemCount ? .tooFew(itemCount - count) : nil
        }
        if count < range.lowerBound { return .tooFew(range.lowerBound - count) }
        return count > range.upperBound ? .tooMany(count - range.upperBound) : nil
    }

    /// What stops a category going in the puzzle, or staying in it, in words; nil when nothing does.
    func problem(with id: GuidedCategory.ID) -> String? {
        guard let category = category(id) else { return SeriesProblem.notFound.errorDescription }
        if category.openQuestion != nil { return "Answer what couldn't be read first." }
        if let problem = category.problem { return problem }
        if let other = categories.firstIndex(where: { $0.isIn && $0.id != id && $0.name.nameKey == category.name.nameKey }) {
            return "\(category.name.trimmed) is already category \(other + 1) of this puzzle."
        }
        if !category.isIn, inPuzzle.count >= GridDefinition.categoryCountRange.upperBound {
            return "A puzzle can have \(GridDefinition.categoryCountRange.upperBound) categories."
        }
        return countText(for: category)
    }

    private func countText(for category: GuidedCategory) -> String? {
        guard let problem = countProblem(for: category.id) else { return nil }
        let count = category.tickedCount, range = GridDefinition.itemCountRange
        guard let itemCount, inPuzzle.contains(where: { $0.id != category.id }) else {
            return "\(count) ticked. A category has \(range.lowerBound) to \(range.upperBound) items."
        }
        let start = "\(count) ticked, and the others have \(itemCount). "
        switch problem {
        case .tooMany(1): return start + "Untick the one that isn't in this puzzle."
        case .tooMany(let over): return start + "Untick the \(over) that aren't in this puzzle."
        case .tooFew(1): return start + "One more is needed."
        case .tooFew(let under): return start + "\(under) more are needed."
        }
    }

    /// Puts a checked category in the puzzle. Refused with the reason while something stops it;
    /// with differences from the series, nothing happens until each has a choice, and until
    /// no two names are chosen to be the same item (`GuidedCategory.sharedItemProblem(in:)`).
    mutating func next(_ id: GuidedCategory.ID, lists: [SeriesList]) -> GuidedNextOutcome {
        guard let index = categories.firstIndex(where: { $0.id == id }) else {
            return .refused(SeriesProblem.notFound.errorDescription ?? "")
        }
        if let problem = problem(with: id) { return .refused(problem) }
        let name = categories[index].name
        let list = lists.first { $0.name.nameKey == name.nameKey }
        // Two names chosen to be one item are shown where the choices are, to change one.
        if categories[index].hasOpenDifferences(from: list) || categories[index].sharedItemProblem(in: list) != nil { return .differences }
        tracking { work in
            work.categories[index].isIn = true
            work.categories[index].dropSnippets()
            if work.inPuzzle.count == 1 { work.itemCount = work.categories[index].tickedCount }
        }
        return .added
    }

    // MARK: The number of items

    /// The number "Use 5 of Everything" on a category's page would make the puzzle's: its
    /// ticked count, when that is allowed and not the number already. Nil when it isn't offered.
    func countToUse(from id: GuidedCategory.ID) -> Int? {
        guard let count = category(id)?.tickedCount, GridDefinition.itemCountRange.contains(count),
              let itemCount, count != itemCount, inPuzzle.contains(where: { $0.id != id }) else { return nil }
        return count
    }

    /// Makes a category's ticked count the puzzle's number. The other categories then say how many they lack.
    mutating func useCount(from id: GuidedCategory.ID) {
        guard let count = countToUse(from: id) else { return }
        tracking { work in
            work.countBefore = work.countBefore ?? work.itemCount
            work.itemCount = count
        }
    }

    /// Takes back `useCount(from:)`: "Back to 4 Each".
    mutating func useCountBefore() {
        guard let countBefore else { return }
        tracking { work in
            work.itemCount = countBefore
            work.countBefore = nil
        }
    }

    // MARK: Categories the series has

    /// Whether "Use All" is offered for a category of the series: it isn't in the puzzle, there is
    /// room, and it has exactly the puzzle's number of items (3 to 8 while none is set).
    func canUseAll(_ list: SeriesList) -> Bool { canUse(list.items, of: list) }

    /// Whether these items of a category of the series can go in the puzzle as they are.
    func canUse(_ items: [String], of list: SeriesList) -> Bool {
        guard categoryUsing(listNamed: list.name) == nil, inPuzzle.count < GridDefinition.categoryCountRange.upperBound,
              Set(items.map(\.nameKey)).count == items.count, items.allSatisfy({ list.index(ofItem: $0) != nil }) else { return false }
        return inPuzzle.isEmpty ? GridDefinition.itemCountRange.contains(items.count) : items.count == itemCount
    }

    /// Puts a category of the series in the puzzle with these of its items, in one step. Does
    /// nothing, and answers nil, when `canUse(_:of:)` says no, so a second tap adds nothing.
    @discardableResult
    mutating func use(_ items: [String], of list: SeriesList) -> GuidedCategory.ID? {
        guard canUse(items, of: list) else { return nil }
        var category = GuidedCategory(saved: list, ticking: items)
        category.isIn = true
        tracking { work in
            work.categories.append(category)
            if work.inPuzzle.count == 1 { work.itemCount = items.count }
        }
        return category.id
    }

    // MARK: Clues

    /// Takes the cleaned text of a clue page: after the clues there are, or in their place.
    mutating func takeClues(_ text: String, replacing: Bool = false) {
        clues.take(text, replacing: replacing)
        fillName()
    }

    mutating func setCluesText(_ text: String) {
        clues.setText(text)
        fillName()
    }

    mutating func setClue(at index: Int, to text: String) {
        clues.setClue(at: index, to: text)
        fillName()
    }

    mutating func setSplit(_ split: ClueSplit) {
        clues.split = split
        fillName()
    }

    /// Whether the person can go on to the clues: from the first category, also with one still to check. What is
    /// left of the categories is asked for after the clues and the statements.
    var canGoToClues: Bool { !categories.isEmpty && waiting.isEmpty && unknownPages.isEmpty }

    /// "No, Go to Clues": the clues come next, whatever is left of the categories.
    mutating func goToClues() {
        if canGoToClues, clues.state == .notYet { clues.state = .asked }
    }

    mutating func useClues() { clues.state = .used }
    mutating func skipClues() { clues.state = .skipped }
    mutating func skipStatements() { clues.skipsStatements = true }

    /// Opens the clues' text at a line that says Statements, to type them under it.
    mutating func typeStatements() {
        clues.addStatementsHeading()
        place = .cluesText
    }

    /// The clues that still have a name which was in the puzzle and isn't now, such as one
    /// corrected or unticked since. A name counts only as whole words, and the longest name
    /// wins, as `NameFinder` has it. Nothing is rewritten, and saving doesn't wait for it.
    var staleNames: [GuidedStaleName] {
        let current = Set(puzzleNames.map(\.nameKey))
        let former = formerNames.filter { !current.contains($0.nameKey) }
        guard !former.isEmpty else { return [] }
        let now = inPuzzle.map { PuzzleCategory(name: $0.name, items: $0.tickedNames) }
        let definition = GridDefinition(categories: [PuzzleCategory(name: "", items: former)] + now)
        return clues.texts.enumerated().flatMap { index, text in
            NameFinder.items(in: text, of: definition).filter { $0.category == 0 }.map { GuidedStaleName(clue: index, name: former[$0.item]) }
        }
    }

    // MARK: Photos

    /// Takes what was read on a photo, which stops waiting. A category is added to be checked,
    /// or joins or replaces the one the photo was for. Numbered lines where a category was
    /// asked for go to the clues when the photo is one of several, and are asked about otherwise.
    mutating func take(_ read: GuidedRead, for photo: GuidedPhoto, lists: [SeriesList]) -> GuidedTaken {
        waiting.removeAll { $0.id == photo.id }
        if photo.purpose.isForClues {
            guard !read.text.trimmed.isEmpty else { return .noWords }
            if photo.purpose == .statements {
                clues.takeStatements(read.text)
                fillName()
            } else {
                takeClues(read.text, replacing: photo.purpose == .cluesAgain)
            }
            return .clues(count: clues.texts.count)
        }
        switch read.kind(lists: lists) {
        case .nothing:
            return .noWords
        case .clues(let lineCount):
            guard photo.isAlone else {
                takeClues(read.text)
                return .clues(count: clues.texts.count)
            }
            let page = GuidedUnknownPage(text: read.text, lineCount: lineCount)
            unknownPages.append(page)
            return .asked(page.id)
        case .category(let found):
            return .category(take(found, for: photo.purpose))
        }
    }

    private mutating func take(_ found: CategoryImport, for purpose: GuidedPhotoPurpose) -> GuidedCategory.ID {
        var new = GuidedCategory(read: found)
        switch purpose {
        case .rest(let id) where category(id) != nil:
            edit(id) { $0.add(found) }
            return id
        case .again(let id):
            guard let index = categories.firstIndex(where: { $0.id == id }) else { break }
            new.id = id
            // The new reading is checked again, in the old one's place.
            tracking { $0.categories[index] = new }
            return id
        default:
            break
        }
        add(new)
        return new.id
    }

    /// The page is clues after all.
    mutating func useForClues(_ page: GuidedUnknownPage.ID) {
        guard let found = unknownPages.first(where: { $0.id == page }) else { return }
        unknownPages.removeAll { $0.id == page }
        takeClues(found.text)
    }

    /// The page is a category: its lines are the items. Answers the category to check.
    @discardableResult
    mutating func useAsCategory(_ page: GuidedUnknownPage.ID) -> GuidedCategory.ID? {
        guard let found = unknownPages.first(where: { $0.id == page }) else { return nil }
        unknownPages.removeAll { $0.id == page }
        let category = GuidedCategory(read: GuidedRead(text: found.text).asList)
        add(category)
        return category.id
    }

    /// Forgets a page the person doesn't want.
    mutating func dropUnknownPage(_ page: GuidedUnknownPage.ID) { unknownPages.removeAll { $0.id == page } }

    // MARK: Pictures of unclear words

    /// The puzzle without the pictures of the words that are asked about, and those pictures by
    /// category and question, for a file that keeps them apart.
    var withoutSnippets: (work: GuidedImport, snippets: [String: Data]) {
        var work = self
        var snippets: [String: Data] = [:]
        for index in work.categories.indices {
            for (question, picture) in work.categories[index].snippets {
                snippets["\(work.categories[index].id.uuidString)|\(question)"] = picture
            }
            work.categories[index].dropSnippets()
        }
        return (work, snippets)
    }

    /// Puts back the pictures `withoutSnippets` took out. One whose question is gone is passed over.
    mutating func restore(snippets: [String: Data]) {
        for index in categories.indices {
            let start = categories[index].id.uuidString + "|"
            let own = snippets.filter { $0.key.hasPrefix(start) }.map { (Int($0.key.dropFirst(start.count)) ?? -1, $0.value) }
            categories[index].setSnippets(Dictionary(own, uniquingKeysWith: { first, _ in first }))
        }
    }

    // MARK: Keeping the numbers and old names right

    /// Makes a change that may change the names in the puzzle, and notes the names that left it.
    private mutating func tracking(_ change: (inout GuidedImport) -> Void) {
        let before = puzzleNames
        change(&self)
        let after = Set(puzzleNames.map(\.nameKey))
        for name in before where !after.contains(name.nameKey) && !formerNames.contains(where: { $0.nameKey == name.nameKey }) {
            formerNames.append(name)
        }
        formerNames.removeAll { after.contains($0.nameKey) }
        let counts = inPuzzle.map(\.tickedCount)
        if counts.isEmpty { itemCount = nil }
        if counts.allSatisfy({ $0 == itemCount }) { countBefore = nil }
    }
}
