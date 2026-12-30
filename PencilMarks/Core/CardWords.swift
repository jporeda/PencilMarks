// What the words on a page of cards mean: the category a heading asks
// about, and which property a value belongs to. Pure text rules.

import Foundation

/// Turns the words of a card into the app's names and values.
enum CardWords {
    /// The category a heading is about, or nil when it can't be told.
    static func category(for heading: String) -> String? {
        let words = Set(ItemIcon.words(in: heading))
        func has(_ some: String...) -> Bool { !words.isDisjoint(with: some) }
        if has("where", "location", "locations") { return "Location" }
        if has("who") { return "People" }
        if has("why") { return "Motive" }
        if has("when") { return "Time" }
        if has("weapon", "weapons") { return "Weapons" }
        // Any other question can't be made into a name; a short title is one.
        guard !heading.contains("?"), (1...3).contains(words.count) else { return nil }
        return name(heading)
    }

    /// The best guess for a heading that isn't sure to be understood: what
    /// "HOW WERE THEY RELAXING" asks about is "Relaxing".
    static func bestGuess(for heading: String) -> String {
        let words = heading.replacing("?", with: "").trimmed
        let match = words.lowercased().wholeMatch(of: #/(?:how|what|which) (?:was|were|is|are|did|do|does|had|have) (?:they|he|she|everyone|each) (.+)/#)
        return match.map { sentence(String($0.1)) } ?? value(heading)
    }

    /// A name printed in capitals, as people write it: "THE WHITE SAND BEACH"
    /// is "The White Sand Beach". One that has small letters stays as it is.
    static func name(_ text: String) -> String {
        guard isCapitals(text) else { return text.trimmed }
        let small: Set = ["a", "an", "and", "at", "by", "for", "in", "of", "on", "the", "to", "with"]
        return text.lowercased().split(separator: " ").enumerated().map { index, word in
            index > 0 && small.contains(String(word)) ? String(word) : capitalized(word)
        }.joined(separator: " ")
    }

    /// A value printed in capitals, as a sentence starts: "Light brown".
    static func value(_ text: String) -> String {
        guard isCapitals(text) else { return text.trimmed }
        return sentence(text)
    }

    private static func sentence(_ text: String) -> String {
        let lower = text.lowercased().trimmed
        return lower.prefix(1).uppercased() + lower.dropFirst()
    }

    /// The property a value names itself, with the rest as its value, or nil when it doesn't.
    /// "GREEN EYES" is Eye color, Green.
    static func meaning(of text: String) -> (property: String, value: String)? {
        let key = text.nameKey
        let words = key.split(separator: " ").map(String.init)
        if let match = text.wholeMatch(of: #/([^:]+):\s*(.+)/#) { return (value(String(match.1)), value(String(match.2))) }
        if ["indoors", "outdoors", "indoor", "outdoor"].contains(key) { return ("Indoors or outdoors", value(text)) }
        if words.count > 1, words.last == "eyes" { return ("Eye color", sentence(words.dropLast().joined(separator: " "))) }
        if words.count > 1, words.last == "hair" { return ("Hair color", sentence(words.dropLast().joined(separator: " "))) }
        // An animal's fur is its hair.
        if words.count > 1, words.last == "fur" { return ("Hair color", value(text)) }
        if key == "bald" { return ("Hair color", "Bald") }
        if key.contains(#/^(left|right)[- ](handed|pawed|footed)$/#) || key == "ambidextrous" { return ("Left- or right-handed", value(text)) }
        if let height = height(text) { return ("Height", height) }
        if let match = key.wholeMatch(of: #/(.+?)[- ]?weight/#) { return ("Weight", sentence(String(match.1))) }
        if words.count > 2, words.starts(with: ["made", "of"]) { return ("Made of", sentence(words.dropFirst(2).joined(separator: " "))) }
        if signs.contains(key) { return ("Star sign", value(text)) }
        return nil
    }

    /// A height in feet and inches, such as 6'2", or nil when the text isn't
    /// one. Small print makes the inches mark a star or a digit, and a 0 the letter O.
    private static func height(_ text: String) -> String? {
        guard let match = text.trimmed.wholeMatch(of: #/(\d)\s*['’‘′]\s*(?:([\dOoIl]{1,2})\s*["”“″*'’.]*)?/#) else { return nil }
        guard let inches = match.2 else { return "\(match.1)'" }
        let digits = inches.map { "Oo".contains($0) ? "0" : "Il".contains($0) ? "1" : String($0) }.joined()
        // A foot has twelve inches, so in 5'21 the last digit is the mark.
        return "\(match.1)'\(Int(digits).map { $0 > 11 } == true ? String(digits.prefix(1)) : digits)\""
    }

    /// The last word of a value of several words, which may say what it is
    /// about: "ENTICING VIBES" gives Vibes and Enticing.
    static func lastWord(of text: String) -> (property: String, value: String)? {
        let words = text.trimmingCharacters(in: CharacterSet(charactersIn: " .,:;")).split(separator: " ")
        guard words.count > 1, let last = words.last, last.allSatisfy(\.isLetter) else { return nil }
        return (value(String(last)), value(words.dropLast().joined(separator: " ")))
    }

    private static let signs: Set = ["aries", "taurus", "gemini", "cancer", "leo", "virgo", "libra", "scorpio",
                                     "sagittarius", "capricorn", "aquarius", "pisces"]

    private static func isCapitals(_ text: String) -> Bool { !text.contains(where: \.isLowercase) }

    /// Also after a hyphen and after the O of "O'Neil".
    private static func capitalized(_ word: Substring) -> String {
        var result = ""
        var starts = true
        for letter in word {
            result += starts && letter.isLetter ? letter.uppercased() : String(letter)
            starts = letter == "-" || ("'’".contains(letter) && result.count == 2) || (starts && !letter.isLetter)
        }
        return result
    }
}
