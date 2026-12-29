// The marks a person has made on a logic grid, with undo and redo.
// Holds only the person's own marks; marks added by help are worked out
// from these by `GridInference`.

import Foundation

/// What one square of the grid says.
enum CellMark: String, Codable, Sendable {
    /// Nothing marked.
    case blank
    /// A cross: these two items do not go together.
    case no
    /// A match: these two items go together.
    case yes

    /// The mark as a word, to read and to hear.
    var word: String {
        switch self {
        case .blank: "blank"
        case .no: "cross"
        case .yes: "match"
        }
    }
}

/// A person's marks on a logic grid, and the history of changes to them.
struct GridWork: Codable, Hashable, Sendable {
    /// How many changes can be undone. Every one is saved with the marks, so
    /// without an end each mark would cost more than the last.
    static let mostUndoSteps = 500

    /// The person's marks. A square that is not in the dictionary is blank.
    private(set) var marks: [CellAddress: CellMark] = [:]
    private(set) var undoStack: [GridChange] = []
    private(set) var redoStack: [GridChange] = []

    /// Starts with marks already made and nothing to undo.
    init(marks: [CellAddress: CellMark] = [:]) {
        self.marks = marks.filter { $0.value != .blank }
    }

    var canUndo: Bool { !undoStack.isEmpty }
    var canRedo: Bool { !redoStack.isEmpty }
    /// True when the person has made no marks and has no history.
    var isUntouched: Bool { marks.isEmpty && undoStack.isEmpty && redoStack.isEmpty }

    /// The person's own mark at a square.
    func mark(at address: CellAddress) -> CellMark {
        marks[address] ?? .blank
    }

    /// Sets a square as one change of its own, and clears redo.
    /// Does nothing when the square already has that mark.
    mutating func setMark(_ mark: CellMark, at address: CellAddress) {
        setMarks(mark, at: [address], as: .mark)
    }

    /// Sets squares to one mark as one change, and clears redo. With
    /// `joiningLast` the squares become part of the latest change, so one
    /// Undo takes both back. Squares that already have the mark are left
    /// out; when that is all of them, nothing happens.
    mutating func setMarks(_ mark: CellMark, at addresses: [CellAddress], as action: GridAction,
                           joiningLast: Bool = false) {
        var changes: [MarkChange] = []
        for address in addresses where self.mark(at: address) != mark {
            changes.append(MarkChange(address: address, from: self.mark(at: address), to: mark))
            write(mark, at: address)
        }
        guard !changes.isEmpty else { return }
        if joiningLast, !undoStack.isEmpty {
            undoStack[undoStack.count - 1].squares += changes
        } else {
            remember(GridChange(action: action, squares: changes))
        }
        redoStack.removeAll()
    }

    /// Clears every mark as one change, keeping the history under it.
    /// `state` is what else the restart takes away, for Undo to bring back.
    mutating func restart(from state: RestartedState) {
        remember(GridChange(action: .restart, squares: clearAll(), restarted: state))
        redoStack.removeAll()
    }

    /// Takes back the most recent change and returns it.
    @discardableResult
    mutating func undo() -> GridChange? {
        guard let change = undoStack.popLast() else { return nil }
        for square in change.squares.reversed() { write(square.from, at: square.address) }
        redoStack.append(change)
        return change
    }

    /// Puts back the most recently undone change and returns it. A restart
    /// takes away `state`, as clues may have changed since it was undone.
    @discardableResult
    mutating func redo(restartingFrom state: RestartedState? = nil) -> GridChange? {
        guard var change = redoStack.popLast() else { return nil }
        for square in change.squares { write(square.to, at: square.address) }
        if change.action == .restart, let state { change.restarted = state }
        undoStack.append(change)
        return change
    }

    /// Clears every mark and all history.
    mutating func reset() {
        self = GridWork()
    }

    /// Adds a change to undo, and lets the oldest go when there are too many.
    private mutating func remember(_ change: GridChange) {
        undoStack.append(change)
        undoStack.removeFirst(max(0, undoStack.count - Self.mostUndoSteps))
    }

    private mutating func clearAll() -> [MarkChange] {
        let changes = marks.keys.sorted().map { MarkChange(address: $0, from: mark(at: $0), to: .blank) }
        marks = [:]
        return changes
    }

    private mutating func write(_ mark: CellMark, at address: CellAddress) {
        marks[address] = mark == .blank ? nil : mark
    }
}
