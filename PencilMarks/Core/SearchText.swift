// How search compares text: ignoring case and accents, finding parts of
// words, and marking what was found.

import Foundation

/// Text in pieces, some of them marked as found.
struct MarkedText: Hashable, Sendable {
    struct Piece: Hashable, Sendable {
        var text: String
        var isMarked = false
    }

    var pieces: [Piece]

    init(_ pieces: [Piece]) { self.pieces = pieces }
    init(plain text: String) { pieces = text.isEmpty ? [] : [Piece(text: text)] }

    /// The whole text without marks, for VoiceOver.
    var text: String { pieces.map(\.text).joined() }
    /// The marked parts, in order.
    var found: [String] { pieces.filter(\.isMarked).map(\.text) }

    static func + (first: MarkedText, second: MarkedText) -> MarkedText { MarkedText(first.pieces + second.pieces) }
}

/// Text as search compares it: folded to plain letters, as UTF-8.
struct FoldedText: Hashable, Sendable {
    let bytes: [UInt8]

    init(_ text: String) {
        if text.utf8.allSatisfy({ $0 < 0x80 }) {
            bytes = text.utf8.map(Self.lowercased)
        } else {
            bytes = text.flatMap(Self.folded)
        }
    }

    func contains(_ word: FoldedText) -> Bool { firstPlace(of: word, from: 0) != nil }

    /// Where `word` starts at or after a byte.
    fileprivate func firstPlace(of word: FoldedText, from start: Int) -> Int? {
        guard !word.bytes.isEmpty, start + word.bytes.count <= bytes.count else { return nil }
        return bytes.withUnsafeBytes { text in
            word.bytes.withUnsafeBytes { word in
                guard let base = text.baseAddress, let wordBase = word.baseAddress,
                      let found = memmem(base + start, text.count - start, wordBase, word.count) else { return nil }
                return UnsafeRawPointer(found) - base
            }
        }
    }

    private static func lowercased(_ byte: UInt8) -> UInt8 { (0x41...0x5A).contains(byte) ? byte + 0x20 : byte }

    /// One character as it is compared. Curly quotes, which the keyboard types, match straight ones.
    fileprivate static func folded(_ character: Character) -> [UInt8] {
        if let ascii = character.asciiValue { return [lowercased(ascii)] }
        switch character {
        case "’", "‘": return Array("'".utf8)
        case "“", "”": return Array("\"".utf8)
        default:
            let options: String.CompareOptions = [.caseInsensitive, .diacriticInsensitive, .widthInsensitive]
            return Array(String(character).folding(options: options, locale: nil).utf8)
        }
    }
}

/// The words of a search, each to be found somewhere.
struct SearchWords: Hashable, Sendable {
    let words: [FoldedText]

    init(_ text: String) {
        var seen: Set<FoldedText> = []
        words = text.split(whereSeparator: \.isWhitespace).map { FoldedText(String($0)) }
            .filter { !$0.bytes.isEmpty && seen.insert($0).inserted }
    }

    var isEmpty: Bool { words.isEmpty }

    /// How many of the words are in a text.
    func count(in text: FoldedText) -> Int { words.count(where: text.contains) }

    /// A text with every place that matches a word marked.
    func marked(_ text: String) -> MarkedText {
        let characters = Array(text)
        return pieces(characters, marks(in: characters), from: 0, to: characters.count)
    }

    /// The same on one line, and for a long text only the part around the
    /// first match, cut between words with "…" where text is left out.
    func snippet(of text: String, limit: Int = 110) -> MarkedText {
        let characters = text.map { $0.isNewline ? " " : $0 }
        let marks = marks(in: characters)
        guard characters.count > limit else { return pieces(characters, marks, from: 0, to: characters.count) }
        let match = marks.firstIndex(of: true) ?? 0
        let matchEnd = marks[match...].firstIndex(of: false) ?? characters.count
        var start = max(0, min(match - limit / 3, characters.count - limit))
        if start > 0, let space = characters[start..<match].firstIndex(of: " ") { start = space + 1 }
        var end = min(characters.count, max(start + limit, matchEnd))
        if end < characters.count, let space = characters[matchEnd..<end].lastIndex(of: " ") { end = space }
        let body = pieces(characters, marks, from: start, to: end)
        return MarkedText(plain: start > 0 ? "…" : "") + body + MarkedText(plain: end < characters.count ? "…" : "")
    }

    /// Which characters are part of a match.
    private func marks(in characters: [Character]) -> [Bool] {
        var marks = [Bool](repeating: false, count: characters.count)
        var bytes: [UInt8] = []
        var owners: [Int] = []
        for (index, character) in characters.enumerated() {
            let folded = FoldedText.folded(character)
            bytes += folded
            owners += [Int](repeating: index, count: folded.count)
        }
        let text = FoldedText(bytes: bytes)
        for word in words {
            var start = 0
            while let place = text.firstPlace(of: word, from: start) {
                for byte in place..<place + word.bytes.count { marks[owners[byte]] = true }
                start = place + word.bytes.count
            }
        }
        return marks
    }

    private func pieces(_ characters: [Character], _ marks: [Bool], from start: Int, to end: Int) -> MarkedText {
        var pieces: [MarkedText.Piece] = []
        var index = start
        while index < end {
            let next = marks[index..<end].firstIndex(of: !marks[index]) ?? end
            pieces.append(.init(text: String(characters[index..<next]), isMarked: marks[index]))
            index = next
        }
        return MarkedText(pieces)
    }
}

private extension FoldedText {
    init(bytes: [UInt8]) { self.bytes = bytes }
}
