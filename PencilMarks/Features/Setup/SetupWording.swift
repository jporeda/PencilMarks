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

    /// The line under the Series row. A chosen series that has no room
    /// left somewhere says so, since names past its limits are not added.
    static func seriesFooter(for series: SetupSeries) -> String {
        if series.choice == .none { return "A series keeps names for its puzzles to choose from." }
        var line = "New names you type are added to the series when you save."
        if series.selected?.hasFullList == true {
            line += " A list that already has \(PuzzleSeries.maxItemsPerList) names takes no more."
        }
        if series.selected?.hasEveryList == true {
            line += " The series has \(PuzzleSeries.maxLists) lists, so a new category does not become a list."
        }
        return line
    }

    /// The line under the names in "Choose from Series". `isFull` is true
    /// when as many names are ticked as the category has items.
    static func pickerFooter(isFull: Bool) -> String {
        isFull ? "To choose a different name, untick one first."
               : "Choose fewer and the rest stay blank for you to type."
    }

    /// How many names a series list has, such as "12 names".
    static func nameCount(_ count: Int) -> String {
        switch count {
        case 0: "No names yet"
        case 1: "1 name"
        default: "\(count) names"
        }
    }

    /// The category's own name, or "Category 2" while it has none.
    static func categoryLabel(_ index: Int, in draft: PuzzleDraft) -> String {
        let name = draft.categories.indices.contains(index) ? draft.categories[index].name.trimmed : ""
        return name.isEmpty ? "Category \(index + 1)" : name
    }
}
