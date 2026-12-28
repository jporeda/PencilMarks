// The state behind the setup form: the draft, the clue box, and names that
// were stepped away from so they can come back. No views here.

import Foundation

/// A `PuzzleDraft` being edited. Lowering a count and raising it again
/// brings back what had been typed.
struct SetupForm: Equatable {
    private(set) var draft: PuzzleDraft
    /// Everything in the multi-line clue box.
    var clueText: String {
        didSet { draft.clueTexts = ClueTextParser.clues(from: clueText) }
    }
    /// The widest set of categories and items seen, including hidden ones.
    private var remembered: [PuzzleCategory]

    /// Takes a new or imported draft. Missing categories and items are added
    /// as blanks so every category is the same size; nothing is dropped.
    init(draft original: PuzzleDraft) {
        var draft = original
        let categoryCount = max(draft.categories.count, GridDefinition.categoryCountRange.lowerBound)
        let longest = draft.categories.map(\.items.count).max() ?? 0
        draft.resize(categoryCount: categoryCount,
                     itemCount: max(longest, GridDefinition.itemCountRange.lowerBound))
        let text = Self.clueBoxText(for: draft.clueTexts)
        draft.clueTexts = ClueTextParser.clues(from: text)
        self.draft = draft
        clueText = text
        remembered = draft.categories
    }

    /// Lays clues out one per line, numbering them only when an unnumbered
    /// list would be split differently.
    static func clueBoxText(for clues: [String]) -> String {
        let flat = clues
            .map { $0.components(separatedBy: .newlines).joined(separator: " ").trimmed }
            .filter { !$0.isEmpty }
        let plain = flat.joined(separator: "\n")
        if ClueTextParser.clues(from: plain) == flat { return plain }
        return flat.enumerated().map { "\($0.offset + 1). \($0.element)" }.joined(separator: "\n")
    }

    /// Puts clues read from a page after those in the box.
    mutating func addClues(_ clues: [String]) {
        guard !clues.isEmpty else { return }
        clueText = Self.clueBoxText(for: draft.clueTexts + clues)
    }

    var title: String {
        get { draft.title }
        set { draft.title = newValue }
    }

    var categoryCount: Int { draft.categories.count }
    var itemCount: Int { draft.categories.first?.items.count ?? 0 }

    /// A category's name; empty when there is no such category.
    func categoryName(_ category: Int) -> String {
        draft.categories.indices.contains(category) ? draft.categories[category].name : ""
    }

    mutating func setCategoryName(_ name: String, category: Int) {
        guard draft.categories.indices.contains(category) else { return }
        draft.categories[category].name = name
    }

    /// An item's name; empty when there is no such item.
    func itemName(category: Int, item: Int) -> String {
        guard draft.categories.indices.contains(category),
              draft.categories[category].items.indices.contains(item) else { return "" }
        return draft.categories[category].items[item]
    }

    mutating func setItemName(_ name: String, category: Int, item: Int) {
        guard draft.categories.indices.contains(category),
              draft.categories[category].items.indices.contains(item) else { return }
        draft.categories[category].items[item] = name
    }

    /// Fills a category from a series list (see `PuzzleDraft.fill`). Names
    /// hidden by a lower item count are forgotten for this category, so
    /// raising the count gives blank slots, not names typed before the list
    /// was chosen. Lowering and raising it again still brings back what was filled.
    mutating func fill(category: Int, from list: SeriesList, choosing chosen: Set<String>) {
        guard draft.categories.indices.contains(category) else { return }
        remember()
        draft.fill(category: category, from: list, choosing: chosen)
        remembered[category] = draft.categories[category]
    }

    /// Moves a category to another series list, or to none (see
    /// `PuzzleDraft.move`). Names hidden by a lower item count are forgotten for it.
    mutating func move(category: Int, from old: SeriesList?, to new: SeriesList?) {
        guard draft.categories.indices.contains(category) else { return }
        remember()
        draft.move(category: category, from: old, to: new)
        remembered[category] = draft.categories[category]
    }

    /// The puzzle is being put in another series: names chosen from `old`
    /// leave the form, so they are not saved into `new`. Hidden categories
    /// and items are forgotten, since they may hold such names too.
    mutating func leave(_ old: PuzzleSeries, for new: PuzzleSeries?) {
        for category in draft.categories.indices {
            guard let list = draft.list(for: category, in: old) else { continue }
            draft.move(category: category, from: list, to: new?.list(named: list.name))
        }
        remembered = draft.categories
    }

    mutating func resize(categoryCount newCategoryCount: Int, itemCount newItemCount: Int) {
        remember()
        let oldCategoryCount = categoryCount
        let oldItemCount = itemCount
        draft.resize(categoryCount: newCategoryCount, itemCount: newItemCount)
        for category in draft.categories.indices where remembered.indices.contains(category) {
            let saved = remembered[category]
            if category >= oldCategoryCount {
                draft.categories[category].id = saved.id
                draft.categories[category].name = saved.name
            }
            let firstNew = category >= oldCategoryCount ? 0 : oldItemCount
            for item in draft.categories[category].items.indices
            where item >= firstNew && saved.items.indices.contains(item) {
                draft.categories[category].items[item] = saved.items[item]
            }
        }
    }

    /// Whether the person would lose something by throwing the form away.
    var hasContent: Bool {
        let names = (draft.categories + remembered).flatMap { [$0.name] + $0.items }
        return ([draft.title, clueText] + names).contains { !$0.trimmed.isEmpty }
    }

    private mutating func remember() {
        for (index, category) in draft.categories.enumerated() {
            guard remembered.indices.contains(index) else {
                remembered.append(category)
                continue
            }
            let hidden = remembered[index].items.dropFirst(category.items.count)
            remembered[index] = category
            remembered[index].items += hidden
        }
    }
}
