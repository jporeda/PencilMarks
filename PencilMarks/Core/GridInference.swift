// Works out what a logic grid shows: the person's marks plus any marks the
// switched-on help adds, which squares contradict each other, and which
// matches are settled. Never solves the puzzle from its clues.

import Foundation

/// The mark a square shows, and whether help put it there.
struct EffectiveMark: Hashable, Sendable {
    var mark: CellMark
    /// True when help added the mark; false when the person made it.
    var isFromHelp: Bool

    static let blank = EffectiveMark(mark: .blank, isFromHelp: false)
}

/// What a grid shows after help is applied to the person's marks.
struct GridEvaluation: Sendable {
    /// Every square that is not blank.
    var cells: [CellAddress: EffectiveMark] = [:]
    /// Squares that contradict each other. Empty unless `HelpSettings.flagMistakes` is on.
    var conflicts: Set<CellAddress> = []
    /// True when every row and column of every block has exactly one dot.
    var isFilled = false

    /// The mark a square shows.
    func mark(at address: CellAddress) -> EffectiveMark {
        cells[address] ?? .blank
    }

    /// The item of `category` that is marked with a dot against `item`, if
    /// exactly one is. Nil when none or more than one is marked, or when
    /// `category` is the item's own category.
    func match(for item: ItemRef, inCategory category: Int, itemCount: Int) -> Int? {
        guard category != item.category else { return nil }
        let matches = (0..<itemCount).filter {
            mark(at: CellAddress(item, ItemRef(category: category, item: $0))).mark == .yes
        }
        return matches.count == 1 ? matches[0] : nil
    }
}

/// The rules that turn a person's marks into what the grid shows.
enum GridInference {
    /// Applies the switched-on help to the person's marks.
    static func evaluate(definition: GridDefinition,
                         marks: [CellAddress: CellMark],
                         help: HelpSettings) -> GridEvaluation {
        var evaluation = GridEvaluation()
        for (address, mark) in marks where mark != .blank {
            evaluation.cells[address] = EffectiveMark(mark: mark, isFromHelp: false)
        }
        if help.fillCrosses || help.carryMatches {
            addHelpMarks(to: &evaluation.cells, definition: definition, help: help)
        }
        if help.flagMistakes {
            evaluation.conflicts = conflicts(in: evaluation.cells, definition: definition,
                                             includeCarried: help.carryMatches)
        }
        evaluation.isFilled = isFilled(evaluation.cells, definition: definition)
        return evaluation
    }

    /// Adds help marks to blank squares until nothing more follows.
    /// A mark the person made is never replaced. Each pass works out its
    /// marks from the squares as they stood when the pass began, and a
    /// cross wins over a dot for the same square, so the result is the same
    /// whatever order the squares are visited in, even when the person's
    /// marks contradict each other.
    private static func addHelpMarks(to cells: inout [CellAddress: EffectiveMark],
                                     definition: GridDefinition, help: HelpSettings) {
        while true {
            var proposed: [CellAddress: CellMark] = [:]
            func propose(_ mark: CellMark, at address: CellAddress) {
                guard cells[address] == nil else { return }
                if mark == .no || proposed[address] == nil { proposed[address] = mark }
            }
            for (dot, value) in cells where value.mark == .yes {
                if help.fillCrosses {
                    for other in 0..<definition.itemCount {
                        let sameRow = CellAddress(dot.a, ItemRef(category: dot.b.category, item: other))
                        let sameColumn = CellAddress(ItemRef(category: dot.a.category, item: other), dot.b)
                        for address in [sameRow, sameColumn] where address != dot {
                            propose(.no, at: address)
                        }
                    }
                }
                if help.carryMatches {
                    for third in thirdItems(for: dot, definition: definition) {
                        let viaA = CellAddress(dot.a, third)
                        let viaB = CellAddress(dot.b, third)
                        if let known = cells[viaA] { propose(known.mark, at: viaB) }
                        if let known = cells[viaB] { propose(known.mark, at: viaA) }
                    }
                }
            }
            if proposed.isEmpty { return }
            for (address, mark) in proposed {
                cells[address] = EffectiveMark(mark: mark, isFromHelp: true)
            }
        }
    }

    /// Every item in a category other than the two categories a square pairs.
    private static func thirdItems(for address: CellAddress, definition: GridDefinition) -> [ItemRef] {
        definition.categories.indices
            .filter { $0 != address.a.category && $0 != address.b.category }
            .flatMap { category in
                (0..<definition.itemCount).map { ItemRef(category: category, item: $0) }
            }
    }

    /// Squares that contradict each other: two dots in one row or column of
    /// a block, or a row or column that is all crosses. With `includeCarried`,
    /// also a match whose two items disagree about a third item.
    private static func conflicts(in cells: [CellAddress: EffectiveMark],
                                  definition: GridDefinition,
                                  includeCarried: Bool) -> Set<CellAddress> {
        var found: Set<CellAddress> = []
        for line in lines(of: definition) {
            let marks = line.map { cells[$0]?.mark ?? .blank }
            let dots = line.filter { cells[$0]?.mark == .yes }
            if dots.count > 1 { found.formUnion(dots) }
            if marks.allSatisfy({ $0 == .no }) { found.formUnion(line) }
        }
        guard includeCarried else { return found }
        for (dot, value) in cells where value.mark == .yes {
            for third in thirdItems(for: dot, definition: definition) {
                let viaA = CellAddress(dot.a, third)
                let viaB = CellAddress(dot.b, third)
                if let first = cells[viaA], let second = cells[viaB], first.mark != second.mark {
                    found.formUnion([dot, viaA, viaB])
                }
            }
        }
        return found
    }

    private static func isFilled(_ cells: [CellAddress: EffectiveMark], definition: GridDefinition) -> Bool {
        let all = lines(of: definition)
        return !all.isEmpty && all.allSatisfy { line in
            line.filter { cells[$0]?.mark == .yes }.count == 1
        }
    }

    /// Every row and every column of every pairing of two categories, each
    /// as the list of its squares.
    private static func lines(of definition: GridDefinition) -> [[CellAddress]] {
        let count = definition.itemCount
        var result: [[CellAddress]] = []
        for first in definition.categories.indices {
            for second in definition.categories.indices where second > first {
                for fixed in 0..<count {
                    result.append((0..<count).map {
                        CellAddress(ItemRef(category: first, item: fixed), ItemRef(category: second, item: $0))
                    })
                    result.append((0..<count).map {
                        CellAddress(ItemRef(category: first, item: $0), ItemRef(category: second, item: fixed))
                    })
                }
            }
        }
        return result
    }
}
