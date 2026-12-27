// Turns a clue into one English sentence, using the names of a made
// puzzle and its theme's phrases. Every item is named through its own
// category's phrase, so a sentence can be read only one way.

import Foundation

/// The names and phrases of one made puzzle.
struct PuzzleVocabulary: Sendable {
    /// What the first category's items are, e.g. "people"; nil when that is not known.
    let entityPlural: String?
    /// As in the draft.
    let categories: [PuzzleCategory]
    /// Per category: whether its items are lowercased inside a sentence.
    let lowercasedInClues: [Bool]
    /// Per category.
    let phrases: [CategoryPhrases]
    /// Nil when no category is ordered, so there are no comparison clues.
    let comparisons: ComparisonPhrases?
    /// Index steps-1, for steps 1...N-1.
    let gapTexts: [String]
}

/// Writes clues as sentences.
enum ClueWording {
    /// The clue as one English sentence. `variant` picks between equivalent
    /// wordings (0 or 1); the generator takes it from the attempt's generator.
    /// A clue that names something the vocabulary lacks gives an empty string.
    static func text(for clue: GridClue, in vocabulary: PuzzleVocabulary, variant: Int) -> String {
        let shape = GridShape(categoryCount: vocabulary.categories.count,
                              itemCount: vocabulary.categories.first?.items.count ?? 0)
        guard vocabulary.phrases.count == shape.categoryCount,
              vocabulary.lowercasedInClues.count == shape.categoryCount,
              vocabulary.categories.allSatisfy({ $0.items.count == shape.itemCount }),
              clue.items.allSatisfy(shape.contains) else { return "" }
        return sentence(body(for: clue, in: vocabulary, variant: variant))
    }

    private static func body(for clue: GridClue, in words: PuzzleVocabulary, variant: Int) -> String {
        switch clue {
        case let .same(a, b):
            return subject(a, words) + " " + fill(words.phrases[b.category].positive, item: b, words)
        case let .different(a, b):
            return subject(a, words) + " " + fill(words.phrases[b.category].negative, item: b, words)
        case let .either(a, b, c):
            return subject(a, words) + " " + either(b, c, words)
        case let .allDifferent(list):
            return differentOnes(list, words)
        case .before, .exactly, .adjacent:
            return comparison(clue, words, variant: variant)
        }
    }

    private static func comparison(_ clue: GridClue, _ words: PuzzleVocabulary, variant: Int) -> String {
        guard let comparisons = words.comparisons else { return "" }
        switch clue {
        case .same, .different, .either, .allDifferent:
            return ""
        case let .before(a, b, _):
            return variant == 0 ? fill(comparisons.lower, a, b, words) : fill(comparisons.higher, b, a, words)
        case let .exactly(a, b, steps, _):
            let phrase = variant == 0 ? fill(comparisons.exactlyHigher, b, a, words)
                                      : fill(comparisons.exactlyLower, a, b, words)
            return phrase.replacingOccurrences(of: "{gap}", with: gap(steps, words))
        case let .adjacent(a, b, _):
            return fill(comparisons.apart, a, b, words).replacingOccurrences(of: "{gap}", with: gap(1, words))
        }
    }

    /// An item's name as written inside a sentence. A name two categories
    /// share is followed by its category: "Rose (Flowers)".
    private static func name(_ ref: ItemRef, _ words: PuzzleVocabulary) -> String {
        let name = words.categories[ref.category].items[ref.item]
        let written = words.lowercasedInClues[ref.category] ? name.lowercased() : name
        let isShared = words.categories.enumerated().contains { index, category in
            index != ref.category && category.items.contains { $0.nameKey == name.nameKey }
        }
        return isShared ? "\(written) (\(words.categories[ref.category].name))" : written
    }

    /// The phrase that points at an item's row: "the person who baked the scones".
    private static func subject(_ ref: ItemRef, _ words: PuzzleVocabulary) -> String {
        fill(words.phrases[ref.category].subject, item: ref, words)
    }

    private static func fill(_ phrase: String, item: ItemRef, _ words: PuzzleVocabulary) -> String {
        phrase.replacingOccurrences(of: "{item}", with: name(item, words))
    }

    /// Fills {a} and {b} of a comparison phrase with two subject phrases.
    private static func fill(_ phrase: String, _ a: ItemRef, _ b: ItemRef, _ words: PuzzleVocabulary) -> String {
        phrase.replacingOccurrences(of: "{a}", with: subject(a, words))
            .replacingOccurrences(of: "{b}", with: subject(b, words))
    }

    /// "baked the scones or the muffins"; options from two categories each
    /// keep their own phrase: "baked the scones or came by bus".
    private static func either(_ b: ItemRef, _ c: ItemRef, _ words: PuzzleVocabulary) -> String {
        guard b.category == c.category else {
            return fill(words.phrases[b.category].positive, item: b, words) + " or "
                + fill(words.phrases[c.category].positive, item: c, words)
        }
        return words.phrases[b.category].either
            .replacingOccurrences(of: "{a}", with: name(b, words))
            .replacingOccurrences(of: "{b}", with: name(c, words))
    }

    private static func gap(_ steps: Int, _ words: PuzzleVocabulary) -> String {
        words.gapTexts.indices.contains(steps - 1) ? words.gapTexts[steps - 1] : String(steps)
    }

    /// "These are three different people: Ada; the one who baked the scones;
    /// and Ben". The count comes first and semicolons keep long parts apart.
    private static func differentOnes(_ list: [ItemRef], _ words: PuzzleVocabulary) -> String {
        let parts = list.map { shortened(subject($0, words)) }
        guard let entityPlural = words.entityPlural else {
            // Bare names, short enough for commas.
            return "No two of these go together: " + parts.dropLast().joined(separator: ", ") + " and " + (parts.last ?? "")
        }
        let joined = parts.dropLast().joined(separator: "; ") + "; and " + (parts.last ?? "")
        return "These are \(OrderedScale.word(for: list.count)) different \(entityPlural): " + joined
    }

    /// "the person who baked the scones" as "the one who baked the scones".
    private static func shortened(_ subject: String) -> String {
        let long = "the person "
        return subject.hasPrefix(long) ? "the one " + subject.dropFirst(long.count) : subject
    }

    /// First letter uppercased, full stop added.
    private static func sentence(_ body: String) -> String {
        body.prefix(1).uppercased() + body.dropFirst() + "."
    }
}
