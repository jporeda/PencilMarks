// A theme for made puzzles: a title, categories with their items, and the
// phrases that turn a clue into a sentence. Themes are data (ThemeBank);
// `problems` checks that one is usable at every puzzle size.

import Foundation

/// How one category's items are spoken of. Placeholders are literal text:
/// {item} in the first three, {a} and {b} in `either`.
struct CategoryPhrases: Hashable, Sendable {
    /// "the person who baked the {item}" (the lead category: "{item}").
    let subject: String
    /// "baked the {item}"
    let positive: String
    /// "did not bake the {item}"
    let negative: String
    /// "baked the {a} or the {b}"
    let either: String
}

/// One category a theme offers, with more items than a puzzle needs.
struct ThemeCategory: Hashable, Sendable {
    let name: String
    /// 8 or more, in the order they should be listed.
    let items: [String]
    /// "Scones" is written "scones" inside a sentence.
    let lowercasedInClues: Bool
    let phrases: CategoryPhrases
}

/// Sentences for the ordered category, without the final full stop.
/// {a} and {b} are subject phrases; {gap} is a gap text such as "two hours".
struct ComparisonPhrases: Hashable, Sendable {
    /// "{a} arrived earlier than {b}"
    let lower: String
    /// "{a} arrived later than {b}"
    let higher: String
    /// "{a} arrived {gap} after {b}"
    let exactlyHigher: String
    /// "{a} arrived {gap} before {b}"
    let exactlyLower: String
    /// "{a} and {b} arrived exactly {gap} apart"
    let apart: String
}

/// A category whose items are in order (times, prices), made from a scale.
struct OrderedThemeCategory: Hashable, Sendable {
    let name: String
    let scale: OrderedScale
    let phrases: CategoryPhrases
    let comparisons: ComparisonPhrases
}

/// Everything needed to name and word a made puzzle.
struct PuzzleTheme: Hashable, Sendable, Identifiable {
    /// Stable, e.g. "bake-sale".
    let id: String
    /// 3 or more, each 20 characters or fewer.
    let titles: [String]
    /// What the lead category's items are, e.g. "people".
    let entityPlural: String
    /// First names.
    let lead: ThemeCategory
    /// 4 or more.
    let others: [ThemeCategory]
    /// 1 or more.
    let ordered: [OrderedThemeCategory]

    /// The longest a title, category name or item may be.
    static let nameLimit = 20

    /// What is wrong with this theme; empty when it is usable at every size.
    var problems: [String] {
        let most = GridDefinition.itemCountRange.upperBound
        var found: [String] = []
        if titles.count < 3 { found.append("fewer than 3 titles") }
        if others.count < GridDefinition.categoryCountRange.upperBound - 2 { found.append("fewer than 4 other categories") }
        if ordered.isEmpty { found.append("no ordered category") }
        for category in [lead] + others where category.items.count < most {
            found.append("\(category.name): fewer than \(most) items")
        }
        for scale in ordered.map(\.scale) where scale.starts.isEmpty || scale.steps.isEmpty {
            found.append("a scale has no start or no step")
        }
        found += nameProblems(itemCount: most) + phraseProblems + clockProblems(itemCount: most)
        return found
    }

    /// Names that are empty, too long, padded with spaces, or used twice.
    private func nameProblems(itemCount: Int) -> [String] {
        let fixed = [lead.name] + others.map(\.name) + ordered.map(\.name)
            + lead.items + others.flatMap(\.items)
        let labels = ordered.flatMap { $0.scale.allLabels(count: itemCount) }
        var found: [String] = []
        for name in titles + fixed + labels
        where name != name.trimmed || name.isEmpty || name.count > Self.nameLimit {
            found.append("\"\(name)\" is empty, padded or over \(Self.nameLimit) characters")
        }
        // Labels repeat between a scale's own starts, so only names are
        // checked against each other, and each label against the names.
        var seen: Set<String> = []
        for name in fixed where !seen.insert(name.lowercased()).inserted {
            found.append("\"\(name)\" is used twice")
        }
        var seenLabels: Set<String> = []
        for label in labels where seenLabels.insert(label.lowercased()).inserted && seen.contains(label.lowercased()) {
            found.append("\"\(label)\" is both a label and a name")
        }
        return found
    }

    /// Phrases that do not hold each of their placeholders exactly once.
    private var phraseProblems: [String] {
        var checks: [(String, [String])] = []
        for phrases in [lead.phrases] + others.map(\.phrases) + ordered.map(\.phrases) {
            checks += [(phrases.subject, ["{item}"]), (phrases.positive, ["{item}"]),
                       (phrases.negative, ["{item}"]), (phrases.either, ["{a}", "{b}"])]
        }
        for comparisons in ordered.map(\.comparisons) {
            checks += [(comparisons.lower, ["{a}", "{b}"]), (comparisons.higher, ["{a}", "{b}"])]
            checks += [comparisons.exactlyHigher, comparisons.exactlyLower, comparisons.apart]
                .map { ($0, ["{a}", "{b}", "{gap}"]) }
        }
        return checks.compactMap { phrase, placeholders in
            let isRight = placeholders.allSatisfy { phrase.components(separatedBy: $0).count == 2 }
            return isRight ? nil : "\"\(phrase)\" needs \(placeholders.joined(separator: ", ")) once each"
        }
    }

    /// Clock scales that run past 11 pm or have no unit for their gaps.
    private func clockProblems(itemCount: Int) -> [String] {
        ordered.filter { $0.scale.kind == .clock }.compactMap { category in
            let scale = category.scale
            let last = (scale.starts.max() ?? 0) + (itemCount - 1) * (scale.steps.max() ?? 0)
            let isRight = (scale.starts.min() ?? 0) >= 1 && last <= 23 && scale.unit != nil
            return isRight ? nil : "\(category.name): clock hours must stay in 1...23 and have a unit"
        }
    }
}
