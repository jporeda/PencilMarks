// One whole change to a grid, as one Undo takes it back: a mark with the
// crosses that came along, a slide, clearing wrong matches, or a restart.

import Foundation

/// One change to one square.
struct MarkChange: Codable, Hashable, Sendable {
    var address: CellAddress
    var from: CellMark
    var to: CellMark
}

/// What the person did, so Undo can say it.
enum GridAction: String, Codable, Sendable {
    /// One square, and any crosses or matches changed with it afterwards.
    case mark
    /// Several squares crossed out at once.
    case crossOut
    case clearWrongMatches
    case restart
}

/// What a restart takes away besides the marks.
struct RestartedState: Codable, Hashable, Sendable {
    /// One clue and its state before the restart.
    struct ClueBefore: Codable, Hashable, Sendable {
        var id: Clue.ID
        var state: ClueState
        /// What a statement was marked as; nil for a clue.
        var truth: StatementTruth?
    }

    var clues: [ClueBefore]
    var wasFinished: Bool
}

/// One step of Undo or Redo.
struct GridChange: Codable, Hashable, Sendable {
    var action: GridAction
    /// In the order they were made; the square the person tapped is first.
    /// A square can be here twice, so undoing goes backwards.
    var squares: [MarkChange]
    /// Only for a restart.
    var restarted: RestartedState?

    init(action: GridAction, squares: [MarkChange], restarted: RestartedState? = nil) {
        self.action = action
        self.squares = squares
        self.restarted = restarted
    }

    private enum CodingKeys: String, CodingKey {
        case action, squares, restarted
    }

    /// Also reads a history saved as one `MarkChange` per step, the shape
    /// of puzzles saved by the app's first versions.
    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        guard container.contains(.squares) else {
            self.init(action: .mark, squares: [try MarkChange(from: decoder)])
            return
        }
        self.init(action: try container.decode(GridAction.self, forKey: .action),
                  squares: try container.decode([MarkChange].self, forKey: .squares),
                  restarted: try container.decodeIfPresent(RestartedState.self, forKey: .restarted))
    }

    /// Every changed square once, from its first mark to its last, in the
    /// order first changed. Squares that ended as they began are left out.
    var net: [MarkChange] {
        var result: [MarkChange] = []
        var places: [CellAddress: Int] = [:]
        for change in squares {
            if let index = places[change.address] {
                result[index].to = change.to
            } else {
                places[change.address] = result.count
                result.append(change)
            }
        }
        return result.filter { $0.from != $0.to }
    }
}
