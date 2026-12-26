// Counts the answers a clue list has, by trying what is left after the
// rules have run. The generator uses it to double-check a made puzzle; a
// "solve this for me" control would use it too. Nothing calls it while the
// person is working on a puzzle unless they ask.

import Foundation

/// What counting the answers found.
enum SolveStatus: Sendable {
    /// Exactly one answer.
    case unique
    /// No answer: the clues contradict each other.
    case none
    /// Two or more answers.
    case multiple
    /// The node limit was reached before it was settled.
    case gaveUp
    /// The shape is not supported or a clue is not valid for it.
    case invalid
}

/// The result of `GridSolver.solve`.
struct SolveOutcome: Sendable {
    let status: SolveStatus
    /// 0, 1 or 2 answers. Two only when status is .multiple. In search order.
    let solutions: [GridSolution]
    /// Search nodes visited (the root counts as 1).
    let nodes: Int
}

/// The counting solver.
enum GridSolver {
    /// Counts answers, stopping at two. `.gaveUp` when `nodeLimit` nodes were
    /// visited without settling it; `.invalid` when the shape is unsupported
    /// or a clue fails `isValid`.
    static func solve(shape: GridShape, clues: [GridClue], nodeLimit: Int = 100_000) -> SolveOutcome {
        guard let grid = PuzzleGrader.startingGrid(shape: shape, clues: clues) else {
            return SolveOutcome(status: .invalid, solutions: [], nodes: 0)
        }
        var search = Search(clues: clues, nodeLimit: nodeLimit)
        search.visit(grid)
        let status: SolveStatus
        switch search.solutions.count {
        case 2: status = .multiple
        case _ where search.gaveUp: status = .gaveUp
        case 1: status = .unique
        default: status = .none
        }
        return SolveOutcome(status: status, solutions: search.solutions, nodes: search.nodes)
    }

    /// One run of the search and what it has found so far.
    private struct Search {
        let clues: [GridClue]
        let nodeLimit: Int
        var solutions: [GridSolution] = []
        var nodes = 0
        var gaveUp = false

        /// Runs the easy and medium rules on the grid, then, if squares are
        /// still open, tries each candidate of the shortest open line.
        mutating func visit(_ start: CandidateGrid) {
            nodes += 1
            var grid = start
            PuzzleGrader.sweep(&grid, clues: clues, upTo: .medium)
            if grid.isContradictory { return }
            if grid.isSolved {
                if let answer = PuzzleGrader.answer(in: grid, clues: clues) { solutions.append(answer) }
                return
            }
            guard let line = Self.shortestOpenLine(in: grid) else { return }
            var options = grid.mask(line.category, line.item, line.other)
            while options != 0 {
                if solutions.count >= 2 || gaveUp { return }
                if nodes >= nodeLimit {
                    gaveUp = true
                    return
                }
                var branch = grid
                branch.keep(line.category, line.item, line.other, options & ~(options - 1))
                visit(branch)
                options &= options - 1
            }
        }

        /// The line with the fewest candidates above one, looking only at
        /// a lower category against a higher one; ties go to the lowest
        /// category, then item, then other category.
        static func shortestOpenLine(in grid: CandidateGrid) -> (category: Int, item: Int, other: Int)? {
            var best: (category: Int, item: Int, other: Int)?
            var fewest = Int.max
            for category in 0..<grid.shape.categoryCount {
                for item in 0..<grid.shape.itemCount {
                    for other in (category + 1)..<grid.shape.categoryCount {
                        let count = grid.mask(category, item, other).nonzeroBitCount
                        if count > 1 && count < fewest {
                            fewest = count
                            best = (category, item, other)
                        }
                    }
                }
            }
            return best
        }
    }
}
