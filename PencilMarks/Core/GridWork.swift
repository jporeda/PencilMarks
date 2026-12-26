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
    /// A dot: these two items go together.
    case yes

    /// The next mark when a square is tapped: blank, cross, dot, then blank again.
    var next: CellMark {
        switch self {
        case .blank: .no
        case .no: .yes
        case .yes: .blank
        }
    }
}

/// One change to one square, kept so the change can be undone and redone.
struct MarkChange: Codable, Hashable, Sendable {
    var address: CellAddress
    var from: CellMark
    var to: CellMark
}

/// A person's marks on a logic grid, and the history of changes to them.
struct GridWork: Codable, Hashable, Sendable {
    /// The person's marks. A square that is not in the dictionary is blank.
    private(set) var marks: [CellAddress: CellMark] = [:]
    private(set) var undoStack: [MarkChange] = []
    private(set) var redoStack: [MarkChange] = []

    var canUndo: Bool { !undoStack.isEmpty }
    var canRedo: Bool { !redoStack.isEmpty }
    /// True when the person has made no marks and has no history.
    var isUntouched: Bool { marks.isEmpty && undoStack.isEmpty && redoStack.isEmpty }

    /// The person's own mark at a square.
    func mark(at address: CellAddress) -> CellMark {
        marks[address] ?? .blank
    }

    /// Sets a square, records the change for undo, and clears redo.
    /// Does nothing when the square already has that mark.
    mutating func setMark(_ mark: CellMark, at address: CellAddress) {
        let old = self.mark(at: address)
        guard old != mark else { return }
        write(mark, at: address)
        undoStack.append(MarkChange(address: address, from: old, to: mark))
        redoStack.removeAll()
    }

    /// Moves a square to its next mark (see `CellMark.next`).
    mutating func cycleMark(at address: CellAddress) {
        setMark(mark(at: address).next, at: address)
    }

    /// Takes back the most recent change, if there is one.
    mutating func undo() {
        guard let change = undoStack.popLast() else { return }
        write(change.from, at: change.address)
        redoStack.append(change)
    }

    /// Puts back the most recently undone change, if there is one.
    mutating func redo() {
        guard let change = redoStack.popLast() else { return }
        write(change.to, at: change.address)
        undoStack.append(change)
    }

    /// Clears every mark and all history.
    mutating func reset() {
        self = GridWork()
    }

    private mutating func write(_ mark: CellMark, at address: CellAddress) {
        marks[address] = mark == .blank ? nil : mark
    }
}
