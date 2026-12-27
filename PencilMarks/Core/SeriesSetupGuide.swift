// What a new series still needs before the app can make its puzzles, and
// the one thing to do next. Pure data, no storage or UI.

import Foundation

/// Guides the setup of a series that is not ready yet.
struct SeriesSetupGuide: Equatable, Sendable {
    /// The one next action.
    enum Step: Equatable, Sendable {
        /// A category the series has, which needs more items.
        case addItems(SeriesList)
        /// A category to add, under a suggested name.
        case setUp(String)

        var title: String {
            switch self {
            case .addItems(let list): "Add Items to \(list.name)"
            case .setUp(let name): "Set Up \(name)"
            }
        }
    }

    static let neededCount = GridDefinition.categoryCountRange.lowerBound
    private static let names = ["People", "Places", "Things"]

    /// Categories with enough items for a puzzle, at most `neededCount`.
    let readyCount: Int
    /// Names for the categories still to be added, enough to reach
    /// `neededCount`. A category the person named otherwise takes the place
    /// of the earliest suggestion.
    let suggestions: [String]
    /// Nil once the series is ready.
    let nextStep: Step?

    init(_ series: PuzzleSeries) {
        readyCount = min(series.lists.count(where: SeriesPuzzleForm.isUsable), Self.neededCount)
        let missing = max(Self.neededCount - series.lists.count, 0)
        suggestions = Self.names.filter { series.list(named: $0) == nil }.suffix(missing)
        if readyCount == Self.neededCount {
            nextStep = nil
        } else if let list = series.lists.first(where: { !SeriesPuzzleForm.isUsable($0) }) {
            nextStep = .addItems(list)
        } else {
            nextStep = suggestions.first.map(Step.setUp)
        }
    }

    static func isReady(_ series: PuzzleSeries) -> Bool {
        SeriesPuzzleForm.whatIsMissing(in: series) == nil
    }

    var progressText: String { "\(readyCount) of \(Self.neededCount) categories ready" }

    static let explanation = "The app can make puzzles once \(neededCount) categories have at least "
        + "\(GridDefinition.itemCountRange.lowerBound) items each."

    /// A category's count, with how many items it still needs, such as "2 items, 1 more needed".
    static func countText(of list: SeriesList) -> String {
        let missing = GridDefinition.itemCountRange.lowerBound - list.items.count
        return missing > 0 ? "\(list.itemCountText), \(missing) more needed" : list.itemCountText
    }
}
