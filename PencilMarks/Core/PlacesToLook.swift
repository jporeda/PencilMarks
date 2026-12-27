// Places where the person's own marks may tell them more, for the Help
// page. Nothing here looks at the clues' meaning or at the answer.

import Foundation

/// What "Where to Look" lists.
struct PlacesToLook: Hashable, Sendable {
    struct Place: Hashable, Identifiable, Sendable {
        /// The square to open: the one blank square, or the match.
        var square: CellAddress
        var text: String
        var id: CellAddress { square }
    }

    /// A row or column with one blank square and no match.
    var oneSquareLeft: [Place]
    /// Matches that say more about squares still blank: "Cy and Lantern: 4 more crosses".
    var moreCrosses: [Place]
    /// For example "4 partly done clues"; nil when there are none.
    var partlyDoneTitle: String?
    /// Their numbers: "2, 6, 7 and 10".
    var partlyDoneNumbers: String
    /// The first of them, to open.
    var firstPartlyDone: Clue.ID?

    /// Whether the marks point anywhere. Partly done clues are not shown.
    var isEmpty: Bool { oneSquareLeft.isEmpty && moreCrosses.isEmpty }

    init(definition: GridDefinition, evaluation: GridEvaluation, clues: [Clue]) {
        oneSquareLeft = GridReading.lastBlanks(in: evaluation, definition: definition).map { line in
            Place(square: line.square, text: definition.name(of: line.item)
                  + (definition.section(of: line.square).map { ", in \(definition.sectionName($0))" } ?? ""))
        }
        moreCrosses = evaluation.matches.compactMap { match in
            let count = Set(MarkRules.blankOthers(around: match, in: evaluation, definition: definition)
                            + GridReading.carried(from: match, .no, in: evaluation, definition: definition)).count
            guard count > 0 else { return nil }
            return Place(square: match,
                         text: "\(definition.pairName(match)): \(count) more \(count == 1 ? "cross" : "crosses")")
        }
        let partly = clues.enumerated().filter { $0.element.state == .partlyDone }
        let numbers = partly.map { String($0.offset + 1) }
        partlyDoneTitle = partly.isEmpty ? nil : "\(partly.count) partly done \(partly.count == 1 ? "clue" : "clues")"
        partlyDoneNumbers = numbers.count < 2 ? numbers.joined()
            : numbers.dropLast().joined(separator: ", ") + " and " + numbers[numbers.count - 1]
        firstPartlyDone = partly.first?.element.id
    }
}

/// What follows from the marks alone.
enum GridReading {
    /// One item's row or column with one blank square and no match.
    struct LastBlank: Hashable, Sendable {
        var item: ItemRef
        var square: CellAddress
    }

    /// Every such row and column; a square that is last in both is given once.
    static func lastBlanks(in evaluation: GridEvaluation, definition: GridDefinition) -> [LastBlank] {
        var found: [LastBlank] = []
        for line in GridInference.lines(of: definition) {
            let blanks = line.filter { evaluation.mark(at: $0).mark == .blank }
            guard blanks.count == 1, let square = blanks.first, line.count > 1,
                  !line.contains(where: { evaluation.mark(at: $0).mark == .yes }),
                  !found.contains(where: { $0.square == square }) else { continue }
            found.append(LastBlank(item: line[0].a == line[1].a ? square.a : square.b, square: square))
        }
        return found.sorted { $0.square < $1.square }
    }

    /// Blank squares that must hold `mark`, because the match's two items
    /// share everything and the other one is marked so.
    static func carried(from match: CellAddress, _ mark: CellMark, in evaluation: GridEvaluation,
                        definition: GridDefinition) -> [CellAddress] {
        GridInference.thirdItems(for: match, definition: definition).compactMap { third in
            let first = CellAddress(match.a, third), second = CellAddress(match.b, third)
            switch (evaluation.mark(at: first).mark, evaluation.mark(at: second).mark) {
            case (mark, .blank): return second
            case (.blank, mark): return first
            default: return nil
            }
        }.sorted()
    }

    /// The first marks that can't all be true, or empty when none
    /// disagree: two matches in a line, a match whose items differ about a
    /// third, or a line that is all crosses.
    static func disagreement(in evaluation: GridEvaluation, definition: GridDefinition) -> [CellAddress] {
        let lines = GridInference.lines(of: definition)
        for line in lines {
            let matches = line.filter { evaluation.mark(at: $0).mark == .yes }
            if matches.count > 1 { return Array(matches.prefix(2)) }
        }
        for match in evaluation.matches {
            for third in GridInference.thirdItems(for: match, definition: definition) {
                let first = CellAddress(match.a, third), second = CellAddress(match.b, third)
                let marks = Set([first, second].map { evaluation.mark(at: $0).mark })
                if marks == [.yes, .no] { return [match, first, second] }
            }
        }
        return lines.first { line in line.allSatisfy { evaluation.mark(at: $0).mark == .no } } ?? []
    }
}
