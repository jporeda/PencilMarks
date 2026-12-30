// Moving around an open puzzle: which section is open and which clue is
// being read. Saved, so the puzzle opens there again, but never counted as
// work on the puzzle.

import Foundation

extension GridPuzzleSession {
    /// Opens a section. The clue being read stays.
    func open(_ section: GridBlock) {
        guard definition.blocks.contains(section) else { return }
        changePlace { $0.section = section }
    }

    /// Opens a square's section and outlines the square.
    func open(_ square: CellAddress) {
        guard let section = definition.section(of: square) else { return }
        changePlace {
            $0.section = section
            $0.square = square
        }
    }

    /// Opens the clue's section after the open one, round and round, or its
    /// first when none of them is open. Never marks anything.
    func openNextSection(of clue: Clue) {
        let sections = sections(of: clue)
        guard !sections.isEmpty else { return }
        open(sections[((sections.firstIndex(of: place.section) ?? -1) + 1) % sections.count])
    }

    /// The next or previous section, round and round. VoiceOver's swipes up
    /// and down use this at the largest text sizes, which have no arrows.
    func stepSection(by step: Int) {
        let sections = definition.blocks
        guard let index = sections.firstIndex(of: place.section) else { return }
        open(sections[((index + step) % sections.count + sections.count) % sections.count])
    }

    /// Makes a clue the one being read and opens its section. When the
    /// clue is about the open section too, that one stays open.
    func read(_ id: Clue.ID) {
        guard let subject = subjects[id] else { return }
        let sections = subject.places.map(\.section)
        isHighlighting = true
        changePlace {
            $0.clueID = id
            if let first = sections.first, !sections.contains($0.section) { $0.section = first }
        }
    }

    /// The nearest clue after the one being read, or before it, that isn't done. Nil at the ends.
    func openClue(by step: Int) -> Clue.ID? {
        guard let index = clues.firstIndex(where: { $0.id == place.clueID }) else { return nil }
        return step > 0 ? clues[(index + 1)...].first { $0.state != .done }?.id
            : clues[..<index].last { $0.state != .done }?.id
    }

    /// Reads the next or previous clue, passing over the done ones. Stops at the ends.
    func stepClue(by step: Int) {
        if let id = openClue(by: step) { read(id) }
    }

    /// Goes on from a clue that was done while being read: to the next one that
    /// isn't, or else the one before. With all of them done, none is being read.
    func leaveDoneClue() {
        if let id = openClue(by: 1) ?? openClue(by: -1) { read(id) } else { changePlace { $0.clueID = nil } }
    }

    /// How many matches a section shows, for "2 of 8".
    func matchCount(in section: GridBlock) -> Int { evaluation.matchCount(in: section) }

    var matchesNeeded: Int { definition.matchesNeeded }

    /// What the status row says when the puzzle opens: how to start, or
    /// where the person stopped and their last mark.
    func openingStatus() -> PuzzleStatus? {
        // How to start is no use in a puzzle that can only be looked at.
        if work.marks.isEmpty && !work.canUndo { return lock == nil ? PuzzleStatus(PuzzleWording.firstUse) : nil }
        if isFinished { return nil }
        let title = ReturnWording.stopped(place.day, now: now(), calendar: .current, locale: .current)
        let last = place.square.flatMap { square -> String? in
            let mark = mark(at: square).mark
            return mark == .blank ? nil : "Last mark: \(definition.pairName(square)), \(mark.word)."
        }
        return title == nil && last == nil ? nil : PuzzleStatus(title: title, last ?? "")
    }
}
