// Chooses the names of a made puzzle from a theme: its title, which
// categories and items it uses, and the labels of its ordered category.
// The draw order here is part of what a seed means.

import Foundation

/// The names of one made puzzle.
struct PuzzleNames: Sendable {
    let title: String
    /// The lead category first, the ordered category last.
    let vocabulary: PuzzleVocabulary
}

/// Draws names for a puzzle.
enum PuzzleNaming {
    /// Names for a puzzle of `shape` from `theme`: the title, then which
    /// other categories, then the ordered category, then each category's
    /// items, then the ordered labels' start and step. Categories and items
    /// keep the theme's order. The theme must have no `problems`.
    static func names(from theme: PuzzleTheme, shape: GridShape,
                      using random: inout SeededRandom) -> PuzzleNames {
        let title = theme.titles[random.below(theme.titles.count)]
        let chosen = random.shuffledIndices(theme.others.count).prefix(shape.categoryCount - 2).sorted()
        let ordered = theme.ordered[random.below(theme.ordered.count)]
        let named = [theme.lead] + chosen.map { theme.others[$0] }
        var categories = named.map { category -> PuzzleCategory in
            let picks = random.shuffledIndices(category.items.count).prefix(shape.itemCount).sorted()
            return PuzzleCategory(name: category.name, items: picks.map { category.items[$0] })
        }
        let start = ordered.scale.starts[random.below(ordered.scale.starts.count)]
        let step = ordered.scale.steps[random.below(ordered.scale.steps.count)]
        categories.append(PuzzleCategory(
            name: ordered.name,
            items: ordered.scale.labels(count: shape.itemCount, start: start, step: step)))
        let gaps = (1..<shape.itemCount).map { ordered.scale.gapText(steps: $0, step: step) }
        return PuzzleNames(title: title, vocabulary: PuzzleVocabulary(
            entityPlural: theme.entityPlural,
            categories: categories,
            lowercasedInClues: named.map(\.lowercasedInClues) + [false],
            phrases: named.map(\.phrases) + [ordered.phrases],
            comparisons: ordered.comparisons,
            gapTexts: gaps))
    }
}
