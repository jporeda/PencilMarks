// How hard a made puzzle is: the hardest kind of reasoning step a person
// needs to finish it. Also the rule-limited solver the generator uses to
// test a clue list. Runs only while a puzzle is made or checked, never on
// the person's marks.

import Foundation

/// The three levels a made puzzle can have, by the hardest kind of step it needs.
enum PuzzleDifficulty: Int, CaseIterable, Codable, Sendable, Comparable {
    /// Read each clue once, then cross out, fill the last square, carry matches.
    case easy = 1
    /// Also read a comparison clue again against the grid.
    case medium = 2
    /// Also compare two lines of the grid.
    case hard = 3

    static func < (left: PuzzleDifficulty, right: PuzzleDifficulty) -> Bool {
        left.rawValue < right.rawValue
    }
}

/// What grading a clue list found.
struct PuzzleGrade: Hashable, Sendable {
    /// nil when the reasoning rules cannot finish the puzzle (it needs
    /// guessing, has several answers, or contradicts itself).
    let level: PuzzleDifficulty?
    /// Times a comparison clue had to be read again against the grid.
    let rereadSteps: Int
    /// Times one of the three hard rules was needed.
    let combineSteps: Int
}

/// Grades clue lists and tests them against a level's rules.
enum PuzzleGrader {
    /// Grades by the hardest kind of step the puzzle needs. Invalid clues give level nil.
    ///
    /// A harder rule is tried only when the easier ones are stuck, one step
    /// at a time, so the level does not depend on clue order (the two step
    /// counts can).
    static func grade(shape: GridShape, clues: [GridClue]) -> PuzzleGrade {
        guard var grid = startingGrid(shape: shape, clues: clues) else {
            return PuzzleGrade(level: nil, rereadSteps: 0, combineSteps: 0)
        }
        var rereads = 0
        var combines = 0
        while true {
            GridRules.settle(&grid)
            if grid.isContradictory || grid.isSolved { break }
            if clues.contains(where: { ClueRules.reread($0, on: &grid) }) {
                rereads += 1
            } else if combineOnce(on: &grid, clues: clues) {
                combines += 1
            } else {
                break
            }
        }
        let isFinished = answer(in: grid, clues: clues) != nil
        let level: PuzzleDifficulty? = !isFinished ? nil : combines > 0 ? .hard : rereads > 0 ? .medium : .easy
        return PuzzleGrade(level: level, rereadSteps: rereads, combineSteps: combines)
    }

    /// Whether the rules of `level` and below finish the puzzle.
    static func canSolve(shape: GridShape, clues: [GridClue], upTo level: PuzzleDifficulty) -> Bool {
        guard var grid = startingGrid(shape: shape, clues: clues) else { return false }
        sweep(&grid, clues: clues, upTo: level)
        return answer(in: grid, clues: clues) != nil
    }

    /// The grid's answer, when it is filled in and every clue is true of
    /// it. The rules stop as soon as the grid is full, so clues that
    /// contradict each other can leave a full grid that breaks one of them.
    static func answer(in grid: CandidateGrid, clues: [GridClue]) -> GridSolution? {
        guard let solution = grid.solution, clues.allSatisfy(solution.holds) else { return nil }
        return solution
    }

    /// A blank grid with every clue read once; nil when the shape is not
    /// supported or a clue is not valid for it.
    static func startingGrid(shape: GridShape, clues: [GridClue]) -> CandidateGrid? {
        guard shape.isSupported, clues.allSatisfy({ $0.isValid(in: shape) }) else { return nil }
        var grid = CandidateGrid(shape: shape)
        for clue in clues { ClueRules.readFirst(clue, on: &grid) }
        return grid
    }

    /// Applies the rules of `level` and below until none changes the grid.
    /// The clues must already have been read once onto `grid`. The order
    /// rules run in does not change where this ends.
    static func sweep(_ grid: inout CandidateGrid, clues: [GridClue], upTo level: PuzzleDifficulty) {
        while true {
            GridRules.settle(&grid)
            if grid.isContradictory || grid.isSolved || level == .easy { return }
            var changed = false
            for clue in clues where ClueRules.reread(clue, on: &grid) { changed = true }
            // Cheaper rules first: go back to them before trying the hard ones.
            if changed { continue }
            guard level == .hard else { return }
            for clue in clues where CombineRules.eitherThroughThird(clue, on: &grid, firstOnly: false) {
                changed = true
            }
            if CombineRules.noSharedPartner(&grid, firstOnly: false) { changed = true }
            if CombineRules.lockedSets(&grid, firstOnly: false) { changed = true }
            if !changed { return }
        }
    }

    /// Takes one hard step: the first place a hard rule removes anything,
    /// trying the rules in a fixed order. False when none does.
    private static func combineOnce(on grid: inout CandidateGrid, clues: [GridClue]) -> Bool {
        if clues.contains(where: { CombineRules.eitherThroughThird($0, on: &grid, firstOnly: true) }) {
            return true
        }
        return CombineRules.noSharedPartner(&grid, firstOnly: true)
            || CombineRules.lockedSets(&grid, firstOnly: true)
    }
}
