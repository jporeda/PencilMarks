// The device's spelling dictionary, to notice words on a page that were read wrong.

import UIKit

/// Tells whether a word is one people write, names included.
@MainActor struct KnownWords {
    private let checker = UITextChecker()
    private let language: String = {
        let all = UITextChecker.availableLanguages, own = Locale.current.identifier
        return all.first { $0 == own } ?? all.first { $0.prefix(2) == own.prefix(2) } ?? "en_US"
    }()

    /// Tries the word in small letters and as a name.
    func contains(_ word: String) -> Bool {
        [word.lowercased(), word.capitalized].contains { word in
            checker.rangeOfMisspelledWord(in: word, range: NSRange(location: 0, length: word.utf16.count),
                                          startingAt: 0, wrap: false, language: language).location == NSNotFound
        }
    }
}
