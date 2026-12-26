// A puzzle as it is being typed in or imported, before it is saved.

import Foundation

/// The kinds of puzzle the app supports. The raw value is stored with each puzzle.
enum PuzzleKind: String, Codable, Sendable {
    case logicGrid
}

/// Something that stops a draft from being saved.
enum DraftProblem: Hashable, Sendable {
    case missingTitle
    case tooFewCategories
    case tooManyCategories
    case itemCountOutOfRange
    case unevenItemCounts
    /// The category at this index has no name.
    case unnamedCategory(Int)
    /// The category at this index has an item with no name.
    case unnamedItem(category: Int)
    /// Two items in the category at this index have the same name.
    case duplicateItem(category: Int)
}

/// A logic grid puzzle being typed in or imported. Becomes a saved puzzle
/// once `problems` is empty.
struct PuzzleDraft: Hashable, Sendable {
    var title: String
    var categories: [PuzzleCategory]
    var clueTexts: [String]

    /// A draft with unnamed categories and items of the given size.
    static func blank(categoryCount: Int = 3, itemCount: Int = 4) -> PuzzleDraft {
        PuzzleDraft(title: "",
                    categories: (0..<categoryCount).map { _ in
                        PuzzleCategory(name: "", items: Array(repeating: "", count: itemCount))
                    },
                    clueTexts: [])
    }

    /// Changes how many categories and items the draft has, keeping the
    /// names already typed wherever they still fit.
    mutating func resize(categoryCount: Int, itemCount: Int) {
        while categories.count < categoryCount {
            categories.append(PuzzleCategory(name: "", items: []))
        }
        categories = Array(categories.prefix(categoryCount))
        for index in categories.indices {
            var items = Array(categories[index].items.prefix(itemCount))
            items += Array(repeating: "", count: itemCount - items.count)
            categories[index].items = items
        }
    }

    /// Everything that stops this draft from being saved, in the order a
    /// person would fix it. Names are compared after trimming spaces.
    var problems: [DraftProblem] {
        var found: [DraftProblem] = []
        if title.trimmed.isEmpty { found.append(.missingTitle) }
        if categories.count < GridDefinition.categoryCountRange.lowerBound { found.append(.tooFewCategories) }
        if categories.count > GridDefinition.categoryCountRange.upperBound { found.append(.tooManyCategories) }
        let counts = Set(categories.map(\.items.count))
        if counts.count > 1 {
            found.append(.unevenItemCounts)
        } else if let count = counts.first, !GridDefinition.itemCountRange.contains(count) {
            found.append(.itemCountOutOfRange)
        }
        for (index, category) in categories.enumerated() {
            let names = category.items.map(\.trimmed)
            if category.name.trimmed.isEmpty { found.append(.unnamedCategory(index)) }
            if names.contains(where: \.isEmpty) {
                found.append(.unnamedItem(category: index))
            } else if Set(names.map { $0.lowercased() }).count != names.count {
                found.append(.duplicateItem(category: index))
            }
        }
        return found
    }

    /// The draft with spaces trimmed from every name and empty clues removed.
    var cleaned: PuzzleDraft {
        PuzzleDraft(title: title.trimmed,
                    categories: categories.map {
                        PuzzleCategory(id: $0.id, name: $0.name.trimmed, items: $0.items.map(\.trimmed))
                    },
                    clueTexts: clueTexts.map(\.trimmed).filter { !$0.isEmpty })
    }
}

extension PuzzleDraft {
    /// A saved puzzle's name and its category and item names, ready to be
    /// edited. Holds no clues.
    init(title: String, definition: GridDefinition) {
        self.init(title: title, categories: definition.categories, clueTexts: [])
    }
}

extension GridDefinition {
    /// This puzzle with the names from an edited draft, trimmed. Nil when
    /// the draft has problems or is a different size, so the squares and
    /// the marks in them always stay where they are. Categories keep their ids.
    func renamed(from draft: PuzzleDraft) -> GridDefinition? {
        let names = draft.cleaned.categories
        guard draft.problems.isEmpty, names.count == categories.count,
              names.allSatisfy({ $0.items.count == itemCount }) else { return nil }
        var result = self
        for index in names.indices {
            result.categories[index].name = names[index].name
            result.categories[index].items = names[index].items
        }
        return result
    }
}

extension String {
    /// The string without spaces and line breaks at its start and end.
    var trimmed: String { trimmingCharacters(in: .whitespacesAndNewlines) }
}
