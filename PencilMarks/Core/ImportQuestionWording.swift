// The words of the question about values a page has without saying what
// they are, such as "Left" and "Right" on every card. Used by the category
// import and by the guided photo import. Pure text rules.

import Foundation

/// How the question about unnamed values is put. Nothing here guesses the answer.
enum ImportQuestionWording {
    /// "Left and Right": up to three of the page's own words, each once, then "and others".
    static func listed(_ values: [String]) -> String {
        var keys = Set<String>()
        let words = values.map(\.trimmed).filter { !$0.isEmpty && keys.insert($0.nameKey).inserted }
        let shown = Array(words.prefix(3))
        if words.count > 3 { return shown.joined(separator: ", ") + " and others" }
        if shown.count < 2 { return shown.first ?? "these words" }
        return shown.dropLast().joined(separator: ", ") + " and " + shown[shown.count - 1]
    }

    /// "What are Left and Right?"
    static func title(values: [String]) -> String {
        let words = listed(values)
        return Set(values.map(\.nameKey)).count == 1 ? "What is \(words)?" : "What are \(words)?"
    }

    /// What is asked for, with an example that is the same whatever the page says.
    static func detail(category: String, values: [String]) -> String {
        let each = PropertySuggestions.isPeople(category) ? "each person" : "each item"
        return "The page says this about \(each), but not what it is. Give it a name, such as \(example(category: category, values: values))."
    }

    /// "Don’t Keep Left and Right"
    static func leaveOutTitle(values: [String]) -> String { "Don’t Keep \(listed(values))" }

    /// "The four people are kept either way."
    static func keptEitherWay(category: String, count: Int) -> String {
        let isPeople = PropertySuggestions.isPeople(category)
        if count == 1 { return isPeople ? "The person is kept either way." : "The item is kept either way." }
        let numbers = ["two", "three", "four", "five", "six", "seven", "eight", "nine", "ten"]
        let number = (2...10).contains(count) ? numbers[count - 2] : "\(count)"
        return "The \(number) \(isPeople ? "people" : "items") are kept either way."
    }

    /// Two names a value could have. They are fixed, never a reading of the page: when the
    /// usual pair could be taken for the answer, because the page's words are of that kind,
    /// the other fixed pair is used.
    static func example(category: String, values: [String]) -> String {
        let words = Set(values.flatMap { $0.nameKey.split(separator: " ").map(String.init) })
        let pairs = PropertySuggestions.isPeople(category) ? people : things
        let fits = !words.isDisjoint(with: pairs.kind)
        return fits ? pairs.other : pairs.usual
    }

    private static let people = (usual: "Hair or Job", other: "Town or Hobby",
                                 kind: Set(["hair", "haired", "red", "grey", "gray", "black", "brown", "fair", "blond", "blonde", "white",
                                            "dark", "bald", "job", "work", "works"]))
    private static let things = (usual: "Color or Size", other: "Maker or Price",
                                 kind: Set(["color", "colour", "size", "red", "blue", "green", "yellow", "black", "white", "brown", "grey", "gray",
                                            "small", "large", "big", "medium", "little", "tiny", "huge"]))
}
