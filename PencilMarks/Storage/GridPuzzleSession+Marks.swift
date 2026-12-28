// Marking an open puzzle: taps, slides, the status row's button, undo and
// redo. Each is one change that one Undo takes back.

import Foundation

extension GridPuzzleSession {
    var canUndo: Bool { work.canUndo }
    var canRedo: Bool { work.canRedo }
    /// Every row of every section has a match.
    var isFull: Bool { evaluation.isFilled }

    /// The mark a square shows, with help applied.
    func mark(at address: CellAddress) -> EffectiveMark {
        evaluation.mark(at: address)
    }

    private var wording: PuzzleWording { PuzzleWording(definition: definition) }

    // MARK: Marking

    /// Chooses what taps do from now on.
    func choose(_ tool: MarkTool) {
        guard canChange() else { return }
        use(tool)
        say(PuzzleStatus(PuzzleWording.chosen(tool)))
    }

    /// Does what the chosen tool says to one square, or what `single` says
    /// for this tap alone.
    func tap(_ square: CellAddress, with single: MarkTool? = nil) {
        asOneSave {
            guard canChange(), definition.section(of: square) != nil else { return }
            changePlace { $0.square = square }
            switch (single ?? tool).step(from: mark(at: square).mark) {
            // `step` never answers with `everything`.
            case .everything: break
            case .cross: cross(square)
            case .match: match(square)
            case .clear: clear(square)
            }
        }
    }

    /// Crosses out the blank squares of a slide as one change. Match and
    /// Clear are for one square: with those chosen, it is the last one.
    func slide(over squares: [CellAddress]) {
        asOneSave {
            guard canChange(), let end = squares.last else { return }
            guard squares.count > 1, tool.canSlide else {
                tap(end)
                return
            }
            let blank = squares.filter { definition.section(of: $0) != nil && mark(at: $0).mark == .blank }
            guard let last = blank.last else { return }
            changeWork { $0.setMarks(.no, at: blank, as: .crossOut) }
            changePlace { $0.square = last }
            report(PuzzleStatus(PuzzleWording.crossedOut(blank.count)))
        }
    }

    /// Fills a blank square only, so no mark is lost by accident.
    private func cross(_ square: CellAddress) {
        switch mark(at: square).mark {
        case .no: say(PuzzleStatus(wording.already(square, .no)))
        case .yes: say(PuzzleStatus(wording.isMatch(square)))
        case .blank:
            changeWork { $0.setMark(.no, at: square) }
            if MarkRules.isCrossingOneByOne(work.undoStack), !slideTip.wasShown {
                slideTip.remember()
                report(PuzzleStatus(PuzzleWording.slideTip))
            } else {
                report(PuzzleStatus(wording.state(square, .no)))
            }
        }
    }

    private func match(_ square: CellAddress) {
        guard mark(at: square).mark != .yes else {
            say(PuzzleStatus(wording.already(square, .yes)))
            return
        }
        changeWork { $0.setMark(.yes, at: square) }
        let others = MarkRules.otherMatches(around: square, in: work.marks, definition: definition)
        if others.isEmpty {
            report(matchStatus(square))
        } else {
            let (text, name) = wording.tooMany(square, others: others)
            report(PuzzleStatus(text, offer: .keepOnly(square, name: name)))
        }
    }

    /// A match, with the offer to cross out what it rules out.
    private func matchStatus(_ square: CellAddress) -> PuzzleStatus {
        let count = MarkRules.blankOthers(around: square, in: evaluation, definition: definition).count
        return PuzzleStatus(wording.state(square, .yes), offer: count > 0 ? .crossOutOthers(of: square, count: count) : nil)
    }

    private func clear(_ square: CellAddress) {
        let own = work.mark(at: square)
        guard own != .blank else {
            let shown = mark(at: square).mark
            say(PuzzleStatus(shown == .blank ? wording.already(square, .blank) : wording.madeByHelp(square)))
            return
        }
        changeWork { $0.setMark(.blank, at: square) }
        let count = own == .yes ? crossesLeft(by: [square]).count : 0
        report(PuzzleStatus(wording.cleared(square), offer: count > 0 ? .clearCrosses(of: square, count: count) : nil))
    }

    /// The person's crosses that only these matches, now gone, explained.
    private func crossesLeft(by gone: [CellAddress]) -> [CellAddress] {
        MarkRules.unexplainedCrosses(around: gone, in: work.marks, keeping: evaluation.matches, definition: definition)
    }

    /// Says a mark was made for the person, the same way as after a tap.
    func reportMark(_ square: CellAddress) {
        report(mark(at: square).mark == .yes ? matchStatus(square) : PuzzleStatus(wording.state(square, .no)))
    }

    func reportCrossed(_ count: Int) { report(PuzzleStatus(PuzzleWording.crossedOut(count))) }

    /// Says what a mark did, or that the grid is now full.
    private func report(_ status: PuzzleStatus) {
        guard isFull, !isFinished else {
            say(status)
            return
        }
        say(PuzzleStatus(PuzzleWording.full, offer: checkBlocker == nil ? .checkMarks : .markAsFinished))
    }

    // MARK: Crossing out

    /// The blank squares in the rows and columns of the person's matches.
    var squaresRuledOut: [CellAddress] {
        let ruled = Set(work.marks.filter { $0.value == .yes }.flatMap {
            MarkRules.blankOthers(around: $0.key, in: evaluation, definition: definition)
        })
        return Array(ruled)
    }

    /// Crosses out every square the matches rule out, as one change.
    func crossOutRuledOut() {
        guard canChange() else { return }
        let squares = squaresRuledOut
        guard !squares.isEmpty else { return }
        changeWork { $0.setMarks(.no, at: squares, as: .crossOut) }
        report(PuzzleStatus(PuzzleWording.crossedOut(squares.count)))
    }

    // MARK: The status row's button

    /// Does what the status row offered. `checkMarks` only starts the check.
    func accept(_ offer: PuzzleOffer) {
        asOneSave {
            guard canChange() else { return }
            switch offer {
            case let .crossOutOthers(match, _): crossOutOthers(of: match)
            case let .clearCrosses(match, _): clearCrosses(of: match)
            case let .keepOnly(match, _): keepOnly(match)
            case .doThisEveryTime:
                var newHelp = help
                newHelp.fillCrosses = true
                setHelp(newHelp)
                report(PuzzleStatus(PuzzleWording.fillsCrosses))
            case .clearWrongMatches: clearWrongMatches()
            case let .markNotDone(id): setClueState(.notDone, id: id)
            case .bringBackClue: bringBackClue()
            case .checkMarks: Task { await checkMarks() }
            case .markAsFinished:
                setFinished(true)
                say(nil)
            }
        }
    }

    private func crossOutOthers(of match: CellAddress) {
        guard work.mark(at: match) == .yes else { return }
        let others = MarkRules.blankOthers(around: match, in: evaluation, definition: definition)
        changeWork { $0.setMarks(.no, at: others, as: .crossOut, joiningLast: isLatest(match)) }
        report(PuzzleStatus(PuzzleWording.crossedOut(others.count), offer: help.fillCrosses ? nil : .doThisEveryTime))
    }

    private func clearCrosses(of match: CellAddress) {
        guard work.mark(at: match) != .yes else { return }
        let crosses = crossesLeft(by: [match])
        changeWork { $0.setMarks(.blank, at: crosses, as: .mark, joiningLast: isLatest(match)) }
        say(PuzzleStatus(PuzzleWording.removed(matches: 0, crosses: crosses.count)))
    }

    private func keepOnly(_ match: CellAddress) {
        guard work.mark(at: match) == .yes else { return }
        let others = MarkRules.otherMatches(around: match, in: work.marks, definition: definition)
        changeWork { $0.setMarks(.blank, at: others, as: .mark, joiningLast: isLatest(match)) }
        let crosses = crossesLeft(by: others)
        changeWork { $0.setMarks(.blank, at: crosses, as: .mark, joiningLast: true) }
        report(matchStatus(match))
    }

    /// Whether the latest change was to this square, so more can join it.
    private func isLatest(_ square: CellAddress) -> Bool {
        work.undoStack.last?.squares.first?.address == square
    }

    /// Clears the matches a check showed to be wrong, and the crosses only
    /// they explain, as one change.
    func clearWrongMatches() {
        asOneSave {
            guard canChange(), case let .done(result) = check, !result.wrongMatches.isEmpty else { return }
            let before = evaluation
            let own = result.wrongMatches.filter { work.mark(at: $0) == .yes }
            changeWork { $0.setMarks(.blank, at: own, as: .clearWrongMatches) }
            let crosses = crossesLeft(by: result.wrongMatches)
            changeWork { $0.setMarks(.blank, at: crosses, as: .clearWrongMatches, joiningLast: !own.isEmpty) }
            let gone = before.cells.filter { mark(at: $0.key).mark == .blank }
            say(PuzzleStatus(PuzzleWording.removed(matches: gone.values.filter { $0.mark == .yes }.count,
                                                   crosses: gone.values.filter { $0.mark == .no }.count)))
        }
    }

    // MARK: Undo

    /// Takes back the last whole change, opens its section and says what it was.
    func undo() {
        asOneSave {
            guard canChange(), work.canUndo else { return }
            var undone: GridChange?
            changeWork { undone = $0.undo() }
            guard let undone else { return }
            if let before = undone.restarted {
                changeClues { clues in
                    for index in clues.indices {
                        if let old = before.clues.first(where: { $0.id == clues[index].id }) {
                            clues[index].state = old.state
                            if clues[index].truth != nil { clues[index].truth = old.truth ?? .notMarked }
                        }
                    }
                }
                setFinished(before.wasFinished)
            }
            follow(undone)
            say(PuzzleStatus(wording.undone(undone)))
        }
    }

    func redo() {
        asOneSave {
            guard canChange(), work.canRedo else { return }
            let state = restartedState
            var redone: GridChange?
            changeWork { redone = $0.redo(restartingFrom: state) }
            guard let redone else { return }
            if redone.action == .restart { clearClueStates() }
            follow(redone)
            say(PuzzleStatus(wording.redone(redone)))
        }
    }

    /// Opens the section a change was in. A restart was everywhere.
    private func follow(_ change: GridChange) {
        guard change.action != .restart, let square = change.squares.first?.address else { return }
        open(square)
    }

    /// Clears every mark and sets every clue back to not done and
    /// every statement to not marked, as one change. Notes are kept.
    func restart() {
        asOneSave {
            guard canChange(), !work.marks.isEmpty || isFinished || clues.contains(where: \.isMarked) else { return }
            let state = restartedState
            changeWork { $0.restart(from: state) }
            clearClueStates()
            use(.everything)
            changePlace { $0.square = nil }
            if let first = clues.first { read(first.id) }
            say(PuzzleStatus(PuzzleWording.restarted))
        }
    }

    private var restartedState: RestartedState {
        RestartedState(clues: clues.map { .init(id: $0.id, state: $0.state, truth: $0.truth) }, wasFinished: isFinished)
    }

    private func clearClueStates() {
        changeClues { clues in
            for index in clues.indices {
                clues[index].state = .notDone
                if clues[index].truth != nil { clues[index].truth = .notMarked }
            }
        }
        setFinished(false)
    }

    // MARK: Direct change

    /// Sets the person's mark at a square.
    func setMark(_ mark: CellMark, at address: CellAddress) {
        changeWork { $0.setMark(mark, at: address) }
    }
}
