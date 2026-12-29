// Whether a puzzle put together from photos can be saved, why not, what
// comes next, and what saving does to its series. Pure rules.

import Foundation

/// One thing that stops a `GuidedImport` being saved, with the words for it.
struct GuidedBlock: Hashable, Sendable {
    enum Kind: Hashable, Sendable {
        case photosWaiting
        case unknownPage(GuidedUnknownPage.ID)
        /// A category that was read or opened and isn't in the puzzle yet.
        case checking(GuidedCategory.ID)
        case tooFewCategories
        /// Categories in the puzzle with something wrong, such as too few items.
        case categories([GuidedCategory.ID])
        /// A category the series says something else about, with no choice yet, or with
        /// two names chosen to be the same item.
        case differences(GuidedCategory.ID)
        case cluesUndecided
        case noName
    }

    let kind: Kind
    let text: String
}

/// What the main button of the puzzle page does next.
enum GuidedStep: Hashable, Sendable {
    /// A page looked like clues; the person says what it is.
    case decide(GuidedUnknownPage.ID)
    /// A category waits to be checked.
    case check(GuidedCategory.ID)
    /// A category in the puzzle has something wrong.
    case fix(GuidedCategory.ID)
    /// Take a photo of the category with this number, from 1.
    case photo(category: Int)
    case clues
    case statements
    case save
}

/// Why `GuidedImport.applied(to:)` saved nothing.
enum GuidedSaveProblem: LocalizedError, Hashable, Sendable {
    /// The series says something else than these categories, and the person hasn't chosen.
    case differences([GuidedCategory.ID])
    case notReady(String)

    var errorDescription: String? {
        switch self {
        case .differences: "The series has changed. Choose what is right first."
        case .notReady(let reason): reason
        }
    }
}

extension GuidedImport {
    /// Everything that stops saving, in the order a person would fix it. `lists` are the
    /// series' categories as they are now. Empty when the puzzle can be saved.
    func blocks(lists: [SeriesList]) -> [GuidedBlock] {
        var found: [GuidedBlock] = []
        if !waiting.isEmpty {
            found.append(.init(kind: .photosWaiting, text: waiting.count == 1 ? "A photo is still being read." : "\(waiting.count) photos are still being read."))
        }
        found += unknownPages.map { .init(kind: .unknownPage($0.id), text: "What is this page?") }
        found += checking.map { .init(kind: .checking($0.id), text: "\(label(for: $0.id)) is not in the puzzle yet.") }
        let minimum = GridDefinition.categoryCountRange.lowerBound
        if inPuzzle.count < minimum {
            found.append(.init(kind: .tooFewCategories, text: "A puzzle needs \(minimum) categories. Take or choose category \(inPuzzle.count + 1)."))
        }
        let wrong = inPuzzle.filter { problem(with: $0.id) != nil }
        if !wrong.isEmpty { found.append(.init(kind: .categories(wrong.map(\.id)), text: text(forWrong: wrong))) }
        for category in inPuzzle {
            let list = list(for: category, in: lists)
            let open = category.differences(from: list).count(where: \.isOpen)
            if open == 0, let shared = category.sharedItemProblem(in: list) { found.append(.init(kind: .differences(category.id), text: shared)) }
            guard open > 0 else { continue }
            found.append(.init(kind: .differences(category.id),
                               text: open == 1 ? "Choose one for the difference in \(category.name.trimmed)." : "Choose one for each of the \(open) differences in \(category.name.trimmed)."))
        }
        if !clues.isDecided { found.append(.init(kind: .cluesUndecided, text: "Next: the clues")) }
        if name.trimmed.isEmpty { found.append(.init(kind: .noName, text: "Type a name for the puzzle to save it.")) }
        return found
    }

    /// "4 categories, 4 items each, 6 clues": what is saved, for the last check.
    var summary: String {
        return "\(inPuzzle.count) categories, \(itemCount ?? 0) items each, " + (clues.texts.isEmpty ? "no clues yet" : ClueCount.words(clues.texts))
    }

    /// What there is to continue, for the row that opens the unfinished puzzle.
    var progressText: String {
        let done = inPuzzle.count
        return (done == 0 ? "Started." : done == 1 ? "1 category done." : "\(done) categories done.") + " Nothing was lost."
    }

    /// What is said before the unfinished puzzle is thrown away: "People, Places and Things are thrown away.
    /// Nothing has been added to Manor yet, so Manor stays as it was."
    func startOverMessage(series: String) -> String {
        let names = categories.map { label(for: $0.id) }
        let what = names.isEmpty ? "What you did is"
            : names.count == 1 ? "\(names[0]) is" : names.dropLast().joined(separator: ", ") + " and \(names[names.count - 1]) are"
        return "\(what) thrown away. Nothing has been added to \(series) yet, so \(series) stays as it was."
    }

    /// What the puzzle page's main button does. A category is asked for until the sixth, or
    /// until the person goes on to the clues. Then come the statements, and then what is left of the categories.
    func nextStep(lists: [SeriesList]) -> GuidedStep {
        if let page = unknownPages.first { return .decide(page.id) }
        if clues.state == .asked { return .clues }
        if clues.isDecided, !clues.isStatementsDecided { return .statements }
        if let waiting = checking.first { return .check(waiting.id) }
        if let wrong = inPuzzle.first(where: { problem(with: $0.id) != nil }) { return .fix(wrong.id) }
        let count = inPuzzle.count, range = GridDefinition.categoryCountRange
        if clues.isDecided { return count < range.lowerBound ? .photo(category: count + 1) : .save }
        return count >= range.upperBound ? .clues : .photo(category: count + 1)
    }

    /// The number in "Is there a category 4?": asked from the third category to the sixth,
    /// until the person goes on to the clues. Nil when it isn't asked.
    var categoryAskedFor: Int? {
        let count = inPuzzle.count
        return GridDefinition.categoryCountRange.contains(count) && count < GridDefinition.categoryCountRange.upperBound
            && clues.state == .notYet ? count + 1 : nil
    }

    /// The message of a category's page, and whether it says what stops Next. `series` is the series' name.
    func message(for id: GuidedCategory.ID, series: String) -> (text: String, isProblem: Bool) {
        if let problem = problem(with: id) { return (problem, true) }
        guard let category = category(id) else { return ("", false) }
        if category.isIn { return ("Your other categories and the clues stay as they are.", false) }
        let count = category.tickedCount
        let others = category.kept.items.filter { !category.ticked.contains($0.id) }.map(\.name.trimmed)
        if !others.isEmpty {
            let saved = others.count == 1 ? "\(others[0]) is saved in \(series) only. Leave Out keeps it out of \(series) too."
                : "The \(others.count) others are saved in \(series) only. Leave Out keeps them out of \(series) too."
            return ("\(count) ticked. \(saved)", false)
        }
        return ("Next adds these \(count) to the puzzle.", false)
    }

    /// A category's name, or "Category 2" while it has none.
    func label(for id: GuidedCategory.ID) -> String {
        guard let index = categories.firstIndex(where: { $0.id == id }) else { return "" }
        let name = categories[index].name.trimmed
        return name.isEmpty ? "Category \(index + 1)" : name
    }

    private func list(for category: GuidedCategory, in lists: [SeriesList]) -> SeriesList? {
        lists.first { $0.name.nameKey == category.name.nameKey }
    }

    /// "3 categories need 1 more item each."
    private func text(forWrong wrong: [GuidedCategory]) -> String {
        let counts = wrong.map { countProblem(for: $0.id) }
        guard let first = counts.first, let problem = first, counts.allSatisfy({ $0 == problem }) else {
            return wrong.count == 1 ? self.problem(with: wrong[0].id) ?? "" : "\(wrong.count) categories need a look."
        }
        let who = wrong.count == 1 ? wrong[0].name.trimmed : "\(wrong.count) categories"
        switch problem {
        case .tooFew(let under):
            return "\(who) \(wrong.count == 1 ? "needs" : "need") \(under) more \(under == 1 ? "item" : "items")\(wrong.count == 1 ? "" : " each")."
        case .tooMany(let over):
            return "\(who) \(wrong.count == 1 ? "has" : "have") \(over) too many\(wrong.count == 1 ? "" : " each")."
        }
    }

    // MARK: Saving

    /// The series with the puzzle's categories, items, values and drawings added, and the puzzle
    /// to save with it. `series` is the series as it is now: a difference it has gained since
    /// the pages were checked stops the save until the person chooses. Throws a
    /// `GuidedSaveProblem` and gives nothing while anything stops saving.
    ///
    /// An unticked item goes to the series only. A left-out one goes nowhere.
    func applied(to series: PuzzleSeries) throws -> (series: PuzzleSeries, draft: PuzzleDraft) {
        let stops = blocks(lists: series.lists)
        let open = stops.compactMap { block in
            if case .differences(let id) = block.kind { id } else { nil }
        }
        if stops.count == open.count, !open.isEmpty { throw GuidedSaveProblem.differences(open) }
        if let first = stops.first { throw GuidedSaveProblem.notReady(first.text) }
        var series = series
        var categories: [PuzzleCategory] = []
        for category in inPuzzle {
            let list = series.list(named: category.name)
            guard let plan = category.plan(into: list) else { throw GuidedSaveProblem.differences([category.id]) }
            let id = try list?.id ?? series.addList(named: category.name)
            try series.editList(id) { try plan.apply(to: &$0) }
            categories.append(PuzzleCategory(name: series.list(named: category.name)?.name ?? category.name.trimmed,
                                             items: category.puzzleItems(with: plan)))
        }
        return (series, PuzzleDraft(title: name.trimmed, categories: categories, clueTexts: clues.texts))
    }
}
