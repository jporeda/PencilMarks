// The clues and statements of an open puzzle: their state, words and order, and what each
// one is about.

import Foundation

extension GridPuzzleSession {
    /// A clue's number in the list, from 1.
    func number(of id: Clue.ID) -> Int? {
        clues.firstIndex { $0.id == id }.map { $0 + 1 }
    }

    /// The button back to a skipped clue. Partly done clues count as not
    /// done, as everywhere on screen.
    var clueShortcut: ClueShortcut? {
        let shown = clues.map { clue in
            var clue = clue
            clue.state = clue.state.shown
            return clue
        }
        return ClueShortcut.next(in: shown, reading: place.clueID)
    }

    var doneClueCount: Int { clues.filter { $0.state == .done }.count }

    /// The names a clue mentions.
    func items(in clue: Clue) -> [ItemRef] { subjects[clue.id]?.items ?? [] }

    /// The names of the clue being read, unless their highlight was cleared.
    var highlightedItems: Set<ItemRef> {
        guard isHighlighting, let id = place.clueID else { return [] }
        return Set(subjects[id]?.items ?? [])
    }

    /// The sections with one of the highlighted names at an edge.
    var highlightedSections: Set<GridBlock> {
        let categories = Set(highlightedItems.map(\.category))
        return Set(definition.blocks.filter {
            categories.contains($0.rowCategory) || categories.contains($0.columnCategory)
        })
    }

    /// The sections with a highlighted name at both edges, where the clue's names cross.
    var crossingSections: Set<GridBlock> {
        let categories = Set(highlightedItems.map(\.category))
        return Set(definition.blocks.filter {
            categories.contains($0.rowCategory) && categories.contains($0.columnCategory)
        })
    }

    /// The places in the grid a clue is about.
    func places(in clue: Clue) -> [CluePlace] { subjects[clue.id]?.places ?? [] }

    /// Whether the clue needs a button for each of its places.
    func hasSeveralSections(_ clue: Clue) -> Bool { subjects[clue.id]?.hasSeveralSections ?? false }

    /// The clues that mention a name, in list order.
    func clues(about item: ItemRef) -> [Clue] {
        clues.filter { items(in: $0).contains(item) }
    }

    /// Sets how far the person is with a clue. Not part of Undo.
    func setClueState(_ state: ClueState, id: Clue.ID) {
        asOneSave {
            guard canChange(), let number = number(of: id), clues[number - 1].kind == .clue else { return }
            updateClue(id) { $0.state = state }
            if state == .done, id == place.clueID { leaveDoneClue() }
            if state != .done, place.clueID == nil { read(id) }
            say(PuzzleStatus("Clue \(number) is \(state.word.lowercased()).",
                             offer: state == .done ? .markNotDone(id) : nil))
        }
    }

    /// Marks a statement as true, false or neither. It stays where it is and
    /// goes on being read. Not part of Undo. Does nothing to a clue.
    func setTruth(_ truth: StatementTruth, id: Clue.ID) {
        asOneSave {
            guard canChange(), let number = number(of: id), clues[number - 1].kind == .statement else { return }
            updateClue(id) { $0.truth = truth }
            say(PuzzleStatus("Statement \(number) is \(truth.word.lowercased())."))
        }
    }

    func setClueNote(_ note: String, id: Clue.ID) {
        updateClue(id) { $0.note = note }
    }

    func setClueText(_ text: String, id: Clue.ID) {
        updateClue(id) { $0.text = $0.kind == .statement ? Clue.statementWords(of: text) ?? text : text }
    }

    /// Adds a clue after the others, or a statement when "Statement:" is
    /// before its words. Does nothing when the text is empty.
    func addClue(text: String) {
        asOneSave {
            guard canChange(), !text.trimmed.isEmpty else { return }
            let clue = Clue(line: text.trimmed)
            changeClues { $0.append(clue) }
            if place.clueID == nil { changePlace { $0.clueID = clue.id } }
        }
    }

    /// Adds several clues and statements, all of them or, if the app is closed meanwhile, none.
    func addClues(_ texts: [String]) {
        asOneSave { texts.forEach { addClue(text: $0) } }
    }

    /// Deletes a clue and offers to bring it back. Not part of Undo. When
    /// it was being read, the one after it is read instead.
    func deleteClue(id: Clue.ID) {
        asOneSave {
            guard canChange(), let index = clues.firstIndex(where: { $0.id == id }) else { return }
            let wasBeingRead = place.clueID == id
            let deleted = clues[index]
            deletedClue = (deleted, index, wasBeingRead)
            changeClues { $0.remove(at: index) }
            if wasBeingRead {
                let next = (clues[index...].first { $0.state != .done } ?? clues[..<index].last { $0.state != .done })?.id
                changePlace { $0.clueID = next }
            }
            say(PuzzleStatus("\(deleted.kind.name) \(index + 1) deleted.", offer: .bringBackClue))
        }
    }

    /// Puts the clue deleted last back where it was.
    func bringBackClue() {
        asOneSave {
            guard canChange(), let (clue, index, wasBeingRead) = deletedClue else { return }
            deletedClue = nil
            changeClues { $0.insert(clue, at: min(index, $0.count)) }
            if wasBeingRead { changePlace { $0.clueID = clue.id } }
            say(PuzzleStatus("\(clue.kind.name) \(number(of: clue.id) ?? index + 1) is back."))
        }
    }

    /// Whether the entry can go one place up (-1) or down (1). Clues and statements don't mix.
    func canMove(_ id: Clue.ID, by step: Int) -> Bool {
        guard let index = clues.firstIndex(where: { $0.id == id }), clues.indices.contains(index + step) else { return false }
        return clues[index + step].kind == clues[index].kind
    }

    /// Moves clues within the list; the arguments are those of a SwiftUI list move.
    func moveClues(fromOffsets source: IndexSet, toOffset destination: Int) {
        // Asked before the places are read: taking in another device's change can move the clues.
        guard canChange(), source.allSatisfy(clues.indices.contains) else { return }
        let moving = source.map { clues[$0] }
        var remaining = clues
        for index in source.sorted(by: >) { remaining.remove(at: index) }
        let insertAt = destination - source.filter { $0 < destination }.count
        remaining.insert(contentsOf: moving, at: insertAt)
        changeClues { $0 = remaining }
    }

    private func updateClue(_ id: Clue.ID, _ change: (inout Clue) -> Void) {
        guard canChange(), let index = clues.firstIndex(where: { $0.id == id }) else { return }
        changeClues { change(&$0[index]) }
    }
}
