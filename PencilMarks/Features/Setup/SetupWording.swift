// Plain words for the setup form: what still stops a puzzle from being
// saved, and the lines about series.

import Foundation

/// Turns a `DraftProblem` into a sentence that says what to fix.
enum SetupWording {
    static func message(for problem: DraftProblem, in draft: PuzzleDraft) -> String {
        let categories = GridDefinition.categoryCountRange
        let items = GridDefinition.itemCountRange
        switch problem {
        case .missingTitle:
            return "The puzzle needs a name."
        case .tooFewCategories:
            return "A puzzle needs at least \(categories.lowerBound) categories."
        case .tooManyCategories:
            return "A puzzle can have at most \(categories.upperBound) categories."
        case .itemCountOutOfRange:
            return "Each category needs \(items.lowerBound) to \(items.upperBound) items."
        case .unevenItemCounts:
            return "Every category needs the same number of items."
        case .unnamedCategory(let index):
            return "Category \(index + 1) needs a name."
        case .unnamedItem(let index):
            let names = draft.categories.indices.contains(index) ? draft.categories[index].items : []
            let item = (names.firstIndex { $0.trimmed.isEmpty } ?? 0) + 1
            return "\(categoryLabel(index, in: draft)) item \(item) needs a name."
        case .duplicateItem(let index):
            return "Two items in \(categoryLabel(index, in: draft)) have the same name."
        }
    }

    /// The line under the Series row.
    static func seriesFooter(for series: SetupSeries) -> String {
        series.choice == .none
            ? "A series keeps names for its puzzles to choose from."
            : "New categories and names are added to the series when you save."
    }

    /// The line under the button that reads a category from a page.
    static func importFooter(for series: SetupSeries) -> String {
        series.selected != nil
            ? "What is read is also saved in \(series.label), with its notes, values and drawings."
            : "Names are read from the page. To keep notes, values and drawings too, choose a saved series first."
    }

    /// The line under the names of a series category. `isFull` is true
    /// when as many names are ticked as the category has items.
    static func pickerFooter(isFull: Bool) -> String {
        isFull ? "To choose a different name, untick one first."
               : "Choose fewer and the rest stay blank for you to type."
    }

    /// The category's own name, or "Category 2" while it has none.
    static func categoryLabel(_ index: Int, in draft: PuzzleDraft) -> String {
        let name = draft.categories.indices.contains(index) ? draft.categories[index].name.trimmed : ""
        return name.isEmpty ? "Category \(index + 1)" : name
    }
}
