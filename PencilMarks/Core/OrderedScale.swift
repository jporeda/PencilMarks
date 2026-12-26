// The evenly stepped labels of a made puzzle's ordered category (times,
// prices, scores) and the words for a gap between two of them. Text is
// built from plain integers so it is the same in every region.

import Foundation

/// The unit a gap is counted in, for example "hour" and "hours".
struct ScaleUnit: Hashable, Sendable {
    let singular: String
    let plural: String
}

/// How an ordered category's labels are made.
struct OrderedScale: Hashable, Sendable {
    enum Kind: Hashable, Sendable {
        /// The value is an hour of the day, 1...23, written "7 am", "noon" or
        /// "3 pm". Midnight is outside the range.
        case clock
        /// The value is written between a prefix and a suffix: "$" + "25" + "".
        case number(prefix: String, suffix: String)
    }

    let kind: Kind
    /// The values the lowest label may have; the seed picks one.
    let starts: [Int]
    /// The sizes of the step between labels; the seed picks one.
    let steps: [Int]
    /// nil: the gap is written like a label ("$10"). Otherwise the unit, e.g. ("hour", "hours").
    let unit: ScaleUnit?

    init(kind: Kind, starts: [Int], steps: [Int], unit: (singular: String, plural: String)?) {
        self.kind = kind
        self.starts = starts
        self.steps = steps
        self.unit = unit.map { ScaleUnit(singular: $0.singular, plural: $0.plural) }
    }

    /// `count` labels in ascending order, `step` apart, the lowest for `start`.
    func labels(count: Int, start: Int, step: Int) -> [String] {
        (0..<max(count, 0)).map { label(for: start + $0 * step) }
    }

    /// The label for one value.
    func label(for value: Int) -> String {
        switch kind {
        case .clock:
            if value == 12 { return "noon" }
            let hour = value % 12 == 0 ? 12 : value % 12
            return String(hour) + (value < 12 ? " am" : " pm")
        case let .number(prefix, suffix):
            return prefix + String(value) + suffix
        }
    }

    /// Text for a difference of `steps` positions, e.g. "one hour", "3 years", "$10".
    /// Hours are written in words; every other number is in digits, like its labels.
    func gapText(steps: Int, step: Int) -> String {
        let amount = steps * step
        switch kind {
        case .clock:
            let hours = amount == 1 ? unit?.singular ?? "hour" : unit?.plural ?? "hours"
            return Self.word(for: amount) + " " + hours
        case let .number(prefix, suffix):
            guard let unit else { return prefix + String(amount) + suffix }
            return String(amount) + " " + (amount == 1 ? unit.singular : unit.plural)
        }
    }

    /// Every label this scale can make for a category of `count` items.
    func allLabels(count: Int) -> [String] {
        var found: [String] = []
        for start in starts {
            for step in steps {
                for label in labels(count: count, start: start, step: step) where !found.contains(label) {
                    found.append(label)
                }
            }
        }
        return found
    }

    /// "one" to "ten" as words, digits for anything else.
    static func word(for number: Int) -> String {
        let words = ["one", "two", "three", "four", "five", "six", "seven", "eight", "nine", "ten"]
        return (1...words.count).contains(number) ? words[number - 1] : String(number)
    }
}
