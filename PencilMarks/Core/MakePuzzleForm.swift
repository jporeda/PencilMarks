// The choices for making a puzzle (size, level, theme) and the rules
// between them. Pure data, no storage or UI.

import Foundation

/// What a person has chosen to make. Every value it can hold makes a
/// request the generator accepts.
struct MakePuzzleForm: Equatable, Sendable {
    var categoryCount = 4
    /// Going down to a size with no hard puzzles turns Hard into Medium.
    var itemCount = 4 {
        didSet {
            if !canChoose(level) { level = .medium }
        }
    }
    /// Change with `choose(_:)`, which refuses a level the size can't have.
    private(set) var level = PuzzleDifficulty.easy
    /// A theme from ThemeBank by id; nil is "Surprise me".
    var themeID: String?

    static let surpriseName = "Surprise me"
    static let hardNote = "Hard puzzles need at least 4 items."

    /// Whether this level can be made at the chosen size.
    func canChoose(_ level: PuzzleDifficulty) -> Bool {
        PuzzleGenerator.canMake(level, itemCount: itemCount)
    }

    mutating func choose(_ level: PuzzleDifficulty) {
        if canChoose(level) { self.level = level }
    }

    func request(seed: UInt64) -> GeneratorRequest {
        GeneratorRequest(categoryCount: categoryCount, itemCount: itemCount,
                         difficulty: level, seed: seed, themeID: themeID)
    }

    /// A level in words.
    static func name(of level: PuzzleDifficulty) -> String {
        switch level {
        case .easy: "Easy"
        case .medium: "Medium"
        case .hard: "Hard"
        }
    }

    /// A theme in words: its first title.
    static func name(of theme: PuzzleTheme) -> String {
        theme.titles.first ?? theme.id
    }
}
