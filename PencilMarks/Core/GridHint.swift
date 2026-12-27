// Finds one next mark for the person, and says it in three steps: where,
// why, and only then which mark.

import Foundation

/// One hint. Show `step1`, then `step2`, then `step3` with `squares`.
struct GridHint: Hashable, Sendable {
    /// "Look at People and Cakes."
    var step1: String
    /// "In Cy's row, only one square is blank."
    var step2: String
    /// "Cy and Lemon: match"
    var step3: String
    var section: GridBlock
    /// The squares to mark, all in `section` and all blank.
    var squares: [CellAddress]
    var mark: CellMark
    /// The clue to read again, when the hint comes from one in the list.
    var clueID: Clue.ID?
}

/// Looks for the easiest next step: the grid's own rules first, then the
/// clues, then the harder rules that compare rows and columns. With every
/// mark right and made clues at hand there is always one until the grid is
/// full. Never uses the answer.
struct HintFinder {
    let input: CheckInput
    /// What the marks leave possible, counting what each match rules out.
    private let grid: CandidateGrid

    init(input: CheckInput) {
        self.input = input
        var grid = CandidateGrid(shape: GridShape(categoryCount: input.definition.categories.count,
                                                  itemCount: input.definition.itemCount))
        for (square, value) in input.evaluation.cells {
            if value.mark == .no { grid.exclude(square.a, square.b) }
            guard value.mark == .yes else { continue }
            for other in input.definition.lineMates(of: square) { grid.exclude(other.a, other.b) }
        }
        self.grid = grid
    }

    func find() -> GridHint? {
        lastBlank() ?? carriedMatch() ?? fromClues { ClueRules.readFirst($0, on: &$1) }
            ?? crosses() ?? fromClues { _ = ClueRules.reread($0, on: &$1) } ?? compared()
    }

    private var definition: GridDefinition { input.definition }

    private func lastBlank() -> GridHint? {
        GridReading.lastBlanks(in: input.evaluation, definition: definition).first.flatMap { line in
            guard let section = definition.section(of: line.square) else { return nil }
            let kind = line.item.category == section.rowCategory ? "row" : "column"
            return hint([line.square], .yes,
                        because: "In \(definition.name(of: line.item))'s \(kind), only one square is blank.")
        }
    }

    private func carriedMatch() -> GridHint? {
        for match in input.evaluation.matches {
            let squares = GridReading.carried(from: match, .yes, in: input.evaluation, definition: definition)
            if let square = squares.first { return hint([square], .yes, because: shared(match)) }
        }
        return nil
    }

    private func crosses() -> GridHint? {
        for match in input.evaluation.matches {
            let others = MarkRules.blankOthers(around: match, in: input.evaluation, definition: definition)
            if !others.isEmpty {
                return hint(others, .no, because: "\(definition.pairName(match)) go together, so nothing else "
                            + "in their row and column does.")
            }
            let carried = GridReading.carried(from: match, .no, in: input.evaluation, definition: definition)
            if !carried.isEmpty { return hint(carried, .no, because: shared(match)) }
        }
        return nil
    }

    private func shared(_ match: CellAddress) -> String {
        "\(definition.pairName(match)) go together, so what you marked for one is true of the other."
    }

    /// The first clue that `rule` can get something new out of. Clues in
    /// the list come before ones the person has deleted.
    private func fromClues(_ rule: (GridClue, inout CandidateGrid) -> Void) -> GridHint? {
        let listed = input.listed
        for (number, made) in listed {
            if let found = change(by: { rule(made.clue, &$0) }, items: made.clue.items) {
                return hint(found.squares, found.mark, because: "Read clue \(number) again.", clue: made.id)
            }
        }
        let listedIDs = Set(listed.map(\.clue.id))
        for made in input.made where !listedIDs.contains(made.id) {
            if let found = change(by: { rule(made.clue, &$0) }, items: made.clue.items) {
                return hint(found.squares, found.mark, because: "A clue you deleted says: \(made.text)")
            }
        }
        return nil
    }

    private func compared() -> GridHint? {
        if let found = fromClues({ _ = CombineRules.eitherThroughThird($0, on: &$1, firstOnly: true) }) {
            return found
        }
        if let found = change(by: { _ = CombineRules.noSharedPartner(&$0, firstOnly: true) }) {
            return hint(found.squares, found.mark,
                        because: "Two names here have nothing left in common in another section.")
        }
        return change(by: { _ = CombineRules.lockedSets(&$0, firstOnly: true) }).flatMap {
            hint($0.squares, $0.mark, because: "A few names here share the same few blank squares, "
                 + "so no other name can have them.")
        }
    }

    /// What a rule adds to the marks: a match when it leaves one of `items`
    /// a single place, or else the crosses it gives in one section.
    private func change(by rule: (inout CandidateGrid) -> Void,
                        items: [ItemRef] = []) -> (squares: [CellAddress], mark: CellMark)? {
        var after = grid
        rule(&after)
        guard after.removedCount > grid.removedCount else { return nil }
        for item in items {
            for category in definition.categories.indices where category != item.category {
                let left = after.candidates(of: item, in: category)
                guard left.nonzeroBitCount == 1, left != grid.candidates(of: item, in: category) else { continue }
                let square = CellAddress(item, ItemRef(category: category, item: left.trailingZeroBitCount))
                if input.evaluation.mark(at: square).mark == .blank { return ([square], .yes) }
            }
        }
        let removed = GridInference.squares(of: definition).filter {
            grid.candidates(of: $0.a, in: $0.b.category) & (1 << $0.b.item) != 0
                && after.candidates(of: $0.a, in: $0.b.category) & (1 << $0.b.item) == 0
        }
        return removed.isEmpty ? nil : (removed, .no)
    }

    /// Words a hint for the squares that are in the first one's section.
    private func hint(_ squares: [CellAddress], _ mark: CellMark, because reason: String,
                      clue: Clue.ID? = nil) -> GridHint? {
        guard let first = squares.first, let section = definition.section(of: first) else { return nil }
        let here = squares.filter(section.contains)
        let name = definition.sectionName(section)
        return GridHint(step1: "Look at \(name).", step2: reason,
                        step3: here.count == 1 ? "\(definition.pairName(first)): \(mark.word)"
                            : "\(here.count) crosses in \(name)",
                        section: section, squares: here, mark: mark, clueID: clue)
    }
}

extension GridInference {
    /// Every square of the grid, in order.
    static func squares(of definition: GridDefinition) -> [CellAddress] {
        Set(lines(of: definition).joined()).sorted()
    }
}
