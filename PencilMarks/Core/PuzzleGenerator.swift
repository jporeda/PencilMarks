// Makes a logic grid puzzle: names from a theme, and clues with exactly
// one answer that can be reached without guessing. The answer itself is
// not kept. The same request gives the same puzzle on every device.

import Foundation

/// What to make.
struct GeneratorRequest: Hashable, Sendable {
    var categoryCount: Int
    var itemCount: Int
    var difficulty: PuzzleDifficulty
    var seed: UInt64
    /// A theme from ThemeBank by id; nil lets the seed choose.
    var themeID: String?

    init(categoryCount: Int, itemCount: Int, difficulty: PuzzleDifficulty, seed: UInt64,
         themeID: String? = nil) {
        self.categoryCount = categoryCount
        self.itemCount = itemCount
        self.difficulty = difficulty
        self.seed = seed
        self.themeID = themeID
    }
}

/// A made puzzle.
struct GeneratedPuzzle: Sendable {
    /// Title, categories and clue texts. `problems` is empty. Holds no answer.
    let draft: PuzzleDraft
    /// The clues as data, in the same order as `draft.clueTexts`.
    let clues: [GridClue]
    /// What the puzzle actually grades as. `grade.level` is never nil.
    let grade: PuzzleGrade
    /// False when the attempt budget ran out and this is the closest puzzle found.
    let matchesRequest: Bool
    /// Attempts used, 1 or more.
    let attempts: Int
    /// The theme its names came from; nil for a puzzle made from a series.
    let themeID: String?
}

/// Why a request could not be answered.
enum GeneratorError: Error, Equatable {
    case sizeOutOfRange
    case unknownTheme
}

/// What to make a series' puzzle from: the categories to use, each with at
/// least `itemCount` items.
struct SeriesGeneratorRequest: Hashable, Sendable {
    var title: String
    var lists: [SeriesList]
    var itemCount: Int
    var difficulty: PuzzleDifficulty
    var seed: UInt64
}

/// The puzzle maker.
enum PuzzleGenerator {
    /// Rule-solver work (runs x squares per side of a block) after which no new attempt starts.
    static let workLimit = 250_000

    /// Pure and synchronous; call it off the main thread.
    ///
    /// Tries up to `attemptLimit(for:)` times to make a puzzle of the asked
    /// level and returns the first that is. When none is, returns the
    /// closest one with `matchesRequest` false. Throws only for a size
    /// outside GridDefinition's ranges or a theme id that is not in ThemeBank.
    static func generate(_ request: GeneratorRequest) throws -> GeneratedPuzzle {
        let shape = GridShape(categoryCount: request.categoryCount, itemCount: request.itemCount)
        guard shape.isSupported else { throw GeneratorError.sizeOutOfRange }
        var master = SeededRandom(seed: request.seed)
        var naming = SeededRandom(seed: master.next())
        let theme = try theme(for: request, using: &naming)
        let names = PuzzleNaming.names(from: theme, shape: shape, using: &naming)
        return make(names, shape: shape, difficulty: request.difficulty, themeID: theme.id, using: &master)
    }

    /// The same for a series' puzzle. Its categories have no order, so it
    /// has no comparison clues. Throws only for an unsupported size or a
    /// category with too few items.
    static func generate(_ request: SeriesGeneratorRequest) throws -> GeneratedPuzzle {
        let shape = GridShape(categoryCount: request.lists.count, itemCount: request.itemCount)
        guard shape.isSupported, request.lists.allSatisfy({ $0.items.count >= request.itemCount }) else {
            throw GeneratorError.sizeOutOfRange
        }
        var master = SeededRandom(seed: request.seed)
        var naming = SeededRandom(seed: master.next())
        let names = PuzzleNaming.names(from: request.lists, title: request.title,
                                       itemCount: request.itemCount, using: &naming)
        return make(names, shape: shape, difficulty: request.difficulty, themeID: nil, using: &master)
    }

    /// Tries for clues of the asked level and words them with `names`.
    private static func make(_ names: PuzzleNames, shape: GridShape, difficulty: PuzzleDifficulty,
                             themeID: String?, using master: inout SeededRandom) -> GeneratedPuzzle {
        let isLastOrdered = names.vocabulary.comparisons != nil
        var best: ClueAttempt?
        var bestIsSound = false
        var work = 0
        var used = 0
        for number in 1...attemptLimit(for: shape) {
            var random = SeededRandom(seed: master.next())
            let attempt = ClueSelection.attempt(shape: shape, target: difficulty,
                                                isLastOrdered: isLastOrdered, using: &random)
            used = number
            work += attempt.solverRuns * shape.categoryCount * shape.itemCount
            let isSound = hasOneAnswer(attempt, shape: shape)
            let isMatch = isSound && attempt.grade.level == difficulty
            // An unsound attempt (a bug) is kept only until a sound one turns up.
            if best == nil || isMatch || (isSound && !bestIsSound)
                || (isSound && isCloser(attempt.grade, than: best?.grade, to: difficulty)) {
                best = attempt
                bestIsSound = isSound
            }
            if isMatch || work >= workLimit { break }
        }
        guard let best else { preconditionFailure("attemptLimit(for:) is never below 8") }
        let texts = zip(best.clues, best.variants).map {
            ClueWording.text(for: $0, in: names.vocabulary, variant: $1)
        }
        return GeneratedPuzzle(
            draft: PuzzleDraft(title: names.title, categories: names.vocabulary.categories, clueTexts: texts),
            clues: best.clues, grade: best.grade,
            matchesRequest: bestIsSound && best.grade.level == difficulty,
            attempts: used, themeID: themeID)
    }

    /// Most attempts one call may make: max(8, 960 / (K * N)).
    static func attemptLimit(for shape: GridShape) -> Int {
        max(8, 960 / max(1, shape.categoryCount * shape.itemCount))
    }

    /// False for hard with 3 items per category: a grid that small never
    /// needs a step that compares two lines.
    static func canMake(_ difficulty: PuzzleDifficulty, itemCount: Int) -> Bool {
        GridDefinition.itemCountRange.contains(itemCount) && !(difficulty == .hard && itemCount <= 3)
    }

    private static func theme(for request: GeneratorRequest,
                              using naming: inout SeededRandom) throws -> PuzzleTheme {
        guard let id = request.themeID else { return ThemeBank.all[naming.below(ThemeBank.all.count)] }
        guard let theme = ThemeBank.theme(id: id) else { throw GeneratorError.unknownTheme }
        return theme
    }

    /// The independent check: the counting solver finds exactly one answer
    /// and the rules can finish the puzzle. A failure here is a bug in the rules.
    private static func hasOneAnswer(_ attempt: ClueAttempt, shape: GridShape) -> Bool {
        let isSound = attempt.grade.level != nil
            && GridSolver.solve(shape: shape, clues: attempt.clues).status == .unique
        if !isSound { assertionFailure("A made puzzle does not have exactly one answer") }
        return isSound
    }

    /// Nearer level wins; then more hard steps; then more re-read steps.
    /// On a tie the earlier attempt stays.
    private static func isCloser(_ grade: PuzzleGrade, than other: PuzzleGrade?,
                                 to wanted: PuzzleDifficulty) -> Bool {
        guard let other else { return true }
        func key(_ grade: PuzzleGrade) -> (Int, Int, Int) {
            (-abs((grade.level?.rawValue ?? 0) - wanted.rawValue), grade.combineSteps, grade.rereadSteps)
        }
        return key(grade) > key(other)
    }
}
