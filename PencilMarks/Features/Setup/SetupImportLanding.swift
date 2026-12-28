// Where categories read from pages go in a new puzzle. No views here.

import Foundation

/// The first goes to the category that is open; more go to the blank ones after it.
struct SetupImportLanding: Equatable {
    let first: Int
    private(set) var filled: Set<Int> = []

    init(first: Int) { self.first = first }

    /// The place for the next category, which may be one more than the form
    /// has. Nil when the puzzle is full.
    func next(in form: SetupForm) -> Int? {
        guard !filled.isEmpty else { return first }
        let blank = (0..<form.categoryCount).first { !filled.contains($0) && form.isBlank($0) }
        if let blank { return blank }
        return form.categoryCount < GridDefinition.categoryCountRange.upperBound ? form.categoryCount : nil
    }

    /// Makes the form ready for `count` items at `category`. While no other
    /// category has anything, the puzzle takes the page's size. After that
    /// it only grows, and only when every item has to be in the puzzle.
    mutating func makeRoom(for count: Int, at category: Int, in form: inout SetupForm, needsAll: Bool = false) {
        let range = GridDefinition.itemCountRange
        let wanted = min(max(count, range.lowerBound), range.upperBound)
        let isAlone = (0..<form.categoryCount).allSatisfy { $0 == category || form.isBlank($0) }
        let items = isAlone ? wanted : needsAll ? max(form.itemCount, wanted) : form.itemCount
        form.resize(categoryCount: max(form.categoryCount, category + 1), itemCount: items)
        filled.insert(category)
    }
}

extension SetupForm {
    /// Whether a category has neither a name nor items.
    func isBlank(_ category: Int) -> Bool {
        draft.categories.indices.contains(category)
            && ([draft.categories[category].name] + draft.categories[category].items).allSatisfy(\.trimmed.isEmpty)
    }

    /// A category's items that have a name.
    func itemNames(in category: Int) -> [String] {
        guard draft.categories.indices.contains(category) else { return [] }
        return draft.categories[category].items.map(\.trimmed).filter { !$0.isEmpty }
    }
}
