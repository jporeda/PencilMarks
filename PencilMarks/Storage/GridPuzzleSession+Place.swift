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

    /// Opens one place of a clue. Never marks anything.
    func open(_ place: CluePlace) { open(place.section) }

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

    /// Reads the next or previous clue. Stops at the ends.
    func stepClue(by step: Int) {
        let index = clues.firstIndex { $0.id == place.clueID } ?? 0
        guard clues.indices.contains(index + step) else { return }
        read(clues[index + step].id)
    }

    /// How many matches a section shows, for "2 of 8".
    func matchCount(in section: GridBlock) -> Int { evaluation.matchCount(in: section) }

    var matchesFound: Int { evaluation.matches.count }
    var matchesNeeded: Int { definition.matchesNeeded }

    /// What the status row says when the puzzle opens: how to start, or
    /// where the person stopped and their last mark.
    func openingStatus() -> PuzzleStatus? {
        if work.marks.isEmpty && !work.canUndo { return PuzzleStatus(PuzzleWording.firstUse) }
        if isFinished { return nil }
        let title = ReturnWording.stopped(place.day, now: now(), calendar: .current, locale: .current)
        let last = place.square.flatMap { square -> String? in
            let mark = mark(at: square).mark
            return mark == .blank ? nil : "Last mark: \(definition.pairName(square)), \(mark.word)."
        }
        return title == nil && last == nil ? nil : PuzzleStatus(title: title, last ?? "")
    }
}
